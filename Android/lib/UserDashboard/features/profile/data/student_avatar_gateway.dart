import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../Database/database.dart';
import '../models/student_avatar_photo.dart';

enum StudentAvatarSource { gallery, camera }

abstract class StudentAvatarPicker {
  Future<StudentAvatarPhoto?> pick({
    StudentAvatarSource source = StudentAvatarSource.gallery,
  });
}

class DeviceStudentAvatarPicker implements StudentAvatarPicker {
  DeviceStudentAvatarPicker({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();
  final ImagePicker _picker;
  @override
  Future<StudentAvatarPhoto?> pick({
    StudentAvatarSource source = StudentAvatarSource.gallery,
  }) async {
    try {
      final nativeSource = source == StudentAvatarSource.camera
          ? ImageSource.camera
          : ImageSource.gallery;
      if (nativeSource == ImageSource.camera &&
          !_picker.supportsImageSource(nativeSource)) {
        throw const StudentAvatarProblem('avatarCameraUnavailable');
      }
      final image = await _picker.pickImage(
        source: nativeSource,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 90,
        requestFullMetadata: false,
      );
      if (image == null) return null;
      if (await image.length() > StudentAvatarPhoto.maxBytes)
        throw const StudentAvatarProblem('avatarInvalid');
      final photo = StudentAvatarPhoto(
        name: image.name,
        bytes: await image.readAsBytes(),
      );
      await validateAvatarPhoto(photo);
      return photo;
    } on PlatformException catch (error) {
      throw StudentAvatarProblem(switch (error.code.toLowerCase()) {
        'camera_access_denied' ||
        'camera_access_denied_without_prompt' ||
        'camera_access_restricted' => 'avatarCameraPermission',
        'no_available_camera' ||
        'camera_unavailable' ||
        'no_camera' => 'avatarCameraUnavailable',
        'already_active' => 'avatarPickerBusy',
        'photo_access_denied' ||
        'photo_access_denied_without_prompt' ||
        'photo_access_restricted' ||
        'storage_access_denied' => 'avatarPermission',
        _ => 'avatarPickError',
      });
    }
  }
}

Future<void> validateAvatarPhoto(StudentAvatarPhoto photo) async {
  if (photo.bytes.isEmpty ||
      photo.bytes.length > StudentAvatarPhoto.maxBytes ||
      photo.contentType == null) {
    throw const StudentAvatarProblem('avatarInvalid');
  }
  try {
    final codec = await ui.instantiateImageCodec(
      photo.bytes,
      targetWidth: 1024,
      targetHeight: 1024,
      allowUpscaling: false,
    );
    try {
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
  } catch (_) {
    throw const StudentAvatarProblem('avatarInvalid');
  }
}

abstract class StudentAvatarGateway {
  Future<ProfileModel> upload(String studentId, StudentAvatarPhoto photo);
  Future<ProfileModel> remove(String studentId);
}

class SupabaseStudentAvatarGateway implements StudentAvatarGateway {
  SupabaseStudentAvatarGateway({AuthService? service})
    : _service = service ?? AuthService();
  final AuthService _service;
  void _checkSession(String id) {
    if (_service.currentUser?.id != id)
      throw StateError('Avatar session changed.');
  }

  ProfileModel _checked(String id, ProfileModel profile) {
    _checkSession(id);
    if (profile.id != id || profile.role != UserRole.user)
      throw StateError('Avatar account mismatch.');
    return profile;
  }

  @override
  Future<ProfileModel> upload(
    String studentId,
    StudentAvatarPhoto photo,
  ) async {
    _checkSession(studentId);
    await validateAvatarPhoto(photo);
    _checkSession(studentId);
    final result = await _service.uploadProfileAvatar(
      bytes: photo.bytes,
      fileName: photo.name,
      contentType: photo.contentType!,
    );
    return _checked(studentId, result);
  }

  @override
  Future<ProfileModel> remove(String studentId) async {
    _checkSession(studentId);
    return _checked(studentId, await _service.removeProfileAvatar());
  }
}
