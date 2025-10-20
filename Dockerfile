#
# Multi-stage Docker build for Spring Boot application
# Optimized for Render.com deployment
#
FROM maven:3.9.7-eclipse-temurin-17 AS build

# Set working directory
WORKDIR /app

# Copy Maven files for dependency resolution
COPY pom.xml .
COPY src ./src

# Build the application (skip tests for faster deployment)
RUN mvn clean package -DskipTests

#
# Production stage - minimal runtime image
#
FROM eclipse-temurin:17-jre-alpine

# Add metadata
LABEL maintainer="GPay Minor Team"
LABEL description="GPay Minor Family Wallet Backend"
LABEL version="1.0.0"

# Create app user for security
RUN addgroup -g 1001 -S appgroup && \
    adduser -u 1001 -S appuser -G appgroup

# Set working directory
WORKDIR /app

# Copy the JAR file from build stage
COPY --from=build /app/target/*.jar app.jar

# Create directories for logs and uploads
RUN mkdir -p logs uploads temp && \
    chown -R appuser:appgroup /app

# Switch to non-root user
USER appuser

# Expose port 8081 (your app's default port)
EXPOSE 8081

# Health check - uses the PORT env var or defaults to 8081
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD wget --no-verbose --tries=1 --spider http://localhost:${PORT:-8081}/actuator/health || exit 1

# Run the application
ENTRYPOINT ["java", "-Xmx512m", "-Xms256m", "-jar", "app.jar"]
