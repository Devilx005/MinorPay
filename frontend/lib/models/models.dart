// lib/models.dart

import 'package:flutter/material.dart';

class ParentNotification {
  final String id;
  final String message;
  final String timestamp;
  bool read;
  final String? action;

  ParentNotification({
    required this.id,
    required this.message,
    required this.timestamp,
    required this.read,
    this.action,
  });

  // ✅ Enhanced: Add utility methods
  DateTime get dateTime {
    try {
      return DateTime.parse(timestamp);
    } catch (e) {
      return DateTime.now();
    }
  }

  String get formattedTime {
    final date = dateTime;
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays} days ago';

    return '${date.month}/${date.day}/${date.year}';
  }

  // ✅ Enhanced: Get notification priority
  NotificationPriority get priority {
    final msg = message.toLowerCase();
    if (msg.contains('urgent') || msg.contains('error') || msg.contains('failed')) {
      return NotificationPriority.high;
    }
    if (msg.contains('approval') || msg.contains('request')) {
      return NotificationPriority.medium;
    }
    return NotificationPriority.low;
  }

  // ✅ Enhanced: Get notification type
  NotificationType get type {
    final msg = message.toLowerCase();
    if (msg.contains('approval') || msg.contains('request')) {
      return NotificationType.approval;
    }
    if (msg.contains('transfer') || msg.contains('money') || msg.contains('₹')) {
      return NotificationType.financial;
    }
    if (msg.contains('child') || msg.contains('linked') || msg.contains('family')) {
      return NotificationType.family;
    }
    if (msg.contains('welcome') || msg.contains('account') || msg.contains('system')) {
      return NotificationType.system;
    }
    return NotificationType.general;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'message': message,
      'timestamp': timestamp,
      'read': read,
      'action': action,
    };
  }

  factory ParentNotification.fromJson(Map<String, dynamic> json) {
    return ParentNotification(
      id: json['id']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? DateTime.now().toIso8601String(),
      read: json['read'] ?? false,
      action: json['action']?.toString(),
    );
  }

  // ✅ Enhanced: Copy with method for state updates
  ParentNotification copyWith({
    String? id,
    String? message,
    String? timestamp,
    bool? read,
    String? action,
  }) {
    return ParentNotification(
      id: id ?? this.id,
      message: message ?? this.message,
      timestamp: timestamp ?? this.timestamp,
      read: read ?? this.read,
      action: action ?? this.action,
    );
  }
}

class ChildNotification {
  final String id;
  final String message;
  final String? timestamp;
  bool read;

  ChildNotification({
    required this.id,
    required this.message,
    this.timestamp,
    this.read = false,
  });

  // ✅ Enhanced: Add utility methods
  DateTime get dateTime {
    try {
      return timestamp != null ? DateTime.parse(timestamp!) : DateTime.now();
    } catch (e) {
      return DateTime.now();
    }
  }

  String get formattedTime {
    final date = dateTime;
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${date.month}/${date.day}/${date.year}';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'message': message,
      'timestamp': timestamp,
      'read': read,
    };
  }

  factory ChildNotification.fromJson(Map<String, dynamic> json) {
    return ChildNotification(
      id: json['id']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      timestamp: json['timestamp']?.toString(),
      read: json['read'] ?? false,
    );
  }
}

// ✅ Enhanced: Additional essential models for your parent dashboard
class Child {
  final String id;
  final String name;
  final String username;
  final String? email;
  final double balance;
  final double? spendingLimit;
  final bool isActive;
  final bool accountLocked;
  final DateTime? createdAt;

  Child({
    required this.id,
    required this.name,
    required this.username,
    this.email,
    required this.balance,
    this.spendingLimit,
    this.isActive = true,
    this.accountLocked = false,
    this.createdAt,
  });

  // ✅ Enhanced: Get initials for avatar
  String get initials {
    final words = name.split(' ');
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : 'C';
  }

  // ✅ Enhanced: Get status color
  Color get statusColor {
    if (accountLocked) return Colors.red;
    if (!isActive) return Colors.orange;
    return Colors.green;
  }

  // ✅ Enhanced: Get formatted balance
  String get formattedBalance => '₹${balance.toStringAsFixed(2)}';

  factory Child.fromJson(Map<String, dynamic> json) {
    return Child(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      username: json['username']?.toString() ?? '',
      email: json['email']?.toString(),
      balance: (json['balance'] ?? 0).toDouble(),
      spendingLimit: json['spendingLimit'] != null ? (json['spendingLimit'] as num).toDouble() : null,
      isActive: json['isActive'] ?? true,
      accountLocked: json['accountLocked'] ?? false,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'username': username,
      'email': email,
      'balance': balance,
      'spendingLimit': spendingLimit,
      'isActive': isActive,
      'accountLocked': accountLocked,
      'createdAt': createdAt?.toIso8601String(),
    };
  }
}

class Transaction {
  final String id;
  final double amount;
  final String type;
  final String description;
  final String timestamp;
  final String status;
  final String? senderUsername;
  final String? receiverUsername;
  final String? category;

  Transaction({
    required this.id,
    required this.amount,
    required this.type,
    required this.description,
    required this.timestamp,
    required this.status,
    this.senderUsername,
    this.receiverUsername,
    this.category,
  });

  // ✅ Enhanced: Get transaction direction for current user
  TransactionDirection getDirection(String currentUsername) {
    if (senderUsername == currentUsername) return TransactionDirection.outgoing;
    if (receiverUsername == currentUsername) return TransactionDirection.incoming;
    return TransactionDirection.internal;
  }

  // ✅ Enhanced: Get status color
  Color get statusColor {
    switch (status.toUpperCase()) {
      case 'COMPLETED':
      case 'SUCCESS':
        return Colors.green;
      case 'PENDING':
        return Colors.orange;
      case 'FAILED':
      case 'CANCELLED':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  // ✅ Enhanced: Get formatted amount
  String get formattedAmount => '₹${amount.toStringAsFixed(2)}';

  // ✅ Enhanced: Get date time
  DateTime get dateTime {
    try {
      return DateTime.parse(timestamp);
    } catch (e) {
      return DateTime.now();
    }
  }

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['id']?.toString() ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      type: json['type']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? DateTime.now().toIso8601String(),
      status: json['status']?.toString() ?? 'PENDING',
      senderUsername: json['senderUsername']?.toString(),
      receiverUsername: json['receiverUsername']?.toString(),
      category: json['category']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'amount': amount,
      'type': type,
      'description': description,
      'timestamp': timestamp,
      'status': status,
      'senderUsername': senderUsername,
      'receiverUsername': receiverUsername,
      'category': category,
    };
  }
}

class Approval {
  final String id;
  final String childId;
  final String? childName;
  final String? childUsername;
  final double amount;
  final String description;
  final String timestamp;
  final bool approved;
  final String status;
  final String? category;
  final String? merchantName;

  Approval({
    required this.id,
    required this.childId,
    this.childName,
    this.childUsername,
    required this.amount,
    required this.description,
    required this.timestamp,
    required this.approved,
    required this.status,
    this.category,
    this.merchantName,
  });

  // ✅ Enhanced: Get status color
  Color get statusColor {
    if (approved) return Colors.green;
    if (status.toUpperCase() == 'REJECTED') return Colors.red;
    return Colors.orange;
  }

  // ✅ Enhanced: Get formatted amount
  String get formattedAmount => '₹${amount.toStringAsFixed(2)}';

  // ✅ Enhanced: Get date time
  DateTime get dateTime {
    try {
      return DateTime.parse(timestamp);
    } catch (e) {
      return DateTime.now();
    }
  }

  factory Approval.fromJson(Map<String, dynamic> json) {
    return Approval(
      id: json['id']?.toString() ?? '',
      childId: json['childId']?.toString() ?? '',
      childName: json['childName']?.toString(),
      childUsername: json['childUsername']?.toString(),
      amount: (json['amount'] ?? 0).toDouble(),
      description: json['description']?.toString() ?? '',
      timestamp: json['timestamp']?.toString() ?? DateTime.now().toIso8601String(),
      approved: json['approved'] ?? false,
      status: json['status']?.toString() ?? 'PENDING',
      category: json['category']?.toString(),
      merchantName: json['merchantName']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'childId': childId,
      'childName': childName,
      'childUsername': childUsername,
      'amount': amount,
      'description': description,
      'timestamp': timestamp,
      'approved': approved,
      'status': status,
      'category': category,
      'merchantName': merchantName,
    };
  }
}

class LinkRequest {
  final String id;
  final String childId;
  final String childName;
  final String childUsername;
  final String? childEmail;
  final String timestamp;
  final bool approved;
  final String status;
  final String? requestMessage;

  LinkRequest({
    required this.id,
    required this.childId,
    required this.childName,
    required this.childUsername,
    this.childEmail,
    required this.timestamp,
    required this.approved,
    required this.status,
    this.requestMessage,
  });

  // ✅ Enhanced: Get status color
  Color get statusColor {
    if (approved) return Colors.green;
    if (status.toUpperCase() == 'REJECTED') return Colors.red;
    return Colors.orange;
  }

  // ✅ Enhanced: Get initials for avatar
  String get childInitials {
    final words = childName.split(' ');
    if (words.length >= 2) {
      return '${words[0][0]}${words[1][0]}'.toUpperCase();
    }
    return childName.isNotEmpty ? childName[0].toUpperCase() : 'C';
  }

  // ✅ Enhanced: Get date time
  DateTime get dateTime {
    try {
      return DateTime.parse(timestamp);
    } catch (e) {
      return DateTime.now();
    }
  }

  factory LinkRequest.fromJson(Map<String, dynamic> json) {
    return LinkRequest(
      id: json['id']?.toString() ?? '',
      childId: json['childId']?.toString() ?? '',
      childName: json['childName']?.toString() ?? '',
      childUsername: json['childUsername']?.toString() ?? '',
      childEmail: json['childEmail']?.toString(),
      timestamp: json['timestamp']?.toString() ?? DateTime.now().toIso8601String(),
      approved: json['approved'] ?? false,
      status: json['status']?.toString() ?? 'PENDING',
      requestMessage: json['requestMessage']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'childId': childId,
      'childName': childName,
      'childUsername': childUsername,
      'childEmail': childEmail,
      'timestamp': timestamp,
      'approved': approved,
      'status': status,
      'requestMessage': requestMessage,
    };
  }
}

// ✅ Enhanced: Add useful enums
enum NotificationPriority { low, medium, high }

enum NotificationType {
  approval,
  financial,
  family,
  system,
  general
}

enum TransactionDirection {
  incoming,
  outgoing,
  internal
}

enum UserRole {
  parent,
  child,
  admin
}

// ✅ Enhanced: Add utility extensions
extension NotificationTypeExtension on NotificationType {
  IconData get icon {
    switch (this) {
      case NotificationType.approval:
        return Icons.approval;
      case NotificationType.financial:
        return Icons.account_balance_wallet;
      case NotificationType.family:
        return Icons.family_restroom;
      case NotificationType.system:
        return Icons.settings;
      case NotificationType.general:
        return Icons.notifications;
    }
  }

  Color get color {
    switch (this) {
      case NotificationType.approval:
        return Colors.orange;
      case NotificationType.financial:
        return Colors.green;
      case NotificationType.family:
        return Colors.blue;
      case NotificationType.system:
        return Colors.purple;
      case NotificationType.general:
        return Colors.grey;
    }
  }
}

extension TransactionDirectionExtension on TransactionDirection {
  IconData get icon {
    switch (this) {
      case TransactionDirection.incoming:
        return Icons.arrow_downward;
      case TransactionDirection.outgoing:
        return Icons.arrow_upward;
      case TransactionDirection.internal:
        return Icons.swap_horiz;
    }
  }

  Color get color {
    switch (this) {
      case TransactionDirection.incoming:
        return Colors.green;
      case TransactionDirection.outgoing:
        return Colors.red;
      case TransactionDirection.internal:
        return Colors.blue;
    }
  }
}

// ✅ Enhanced: Add common response wrapper
class ApiResponse<T> {
  final bool success;
  final String? message;
  final T? data;
  final String? error;
  final int? statusCode;

  ApiResponse({
    required this.success,
    this.message,
    this.data,
    this.error,
    this.statusCode,
  });

  factory ApiResponse.success(T data, {String? message}) {
    return ApiResponse(
      success: true,
      data: data,
      message: message,
      statusCode: 200,
    );
  }

  factory ApiResponse.error(String error, {int? statusCode}) {
    return ApiResponse(
      success: false,
      error: error,
      statusCode: statusCode,
    );
  }
}
