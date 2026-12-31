import 'package:flutter/material.dart';

import '../models/chat_message_ui_model.dart';

/// One icon per department, shared by the conversation list and room header.
extension ChatDepartmentIcon on SupportDepartment {
  IconData get chatIcon => switch (this) {
    SupportDepartment.facilities => Icons.handyman_outlined,
    SupportDepartment.cleaner => Icons.cleaning_services_outlined,
    SupportDepartment.parking => Icons.local_parking_outlined,
    SupportDepartment.security => Icons.verified_user_outlined,
  };
}
