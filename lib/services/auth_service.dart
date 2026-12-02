import 'dart:async';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;
import '../models/models.dart';
import 'id_photo_service.dart';

/// AUTHENTICATION: Firebase Auth (email + password).
/// PROFILE DATA: Supabase `profiles` table keyed by Firebase UID.
/// No server-side claims watcher is needed: Supabase RLS keys on the verified
/// Firebase `sub`, and a new account is created inactive/pending until an
/// admin approves it.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final SupabaseClient _db = Supabase.instance.client;
  final IdPhotoService _idPhotoService = IdPhotoService();

  Stream<User?> get authState => _auth.authStateChanges();
  User? get currentFirebaseUser => _auth.currentUser;

  /// Sign in, then load the matching profile row from Supabase.
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return _loadProfile(cred.user!);
  }

  // Completes when the profile row of a brand-new account is inserted, so the
  // AuthGate never loads the profile before it exists (race on sign up).
  Future<void>? _pendingSignup;
  Completer<void>? _pendingSignupCompleter;
  String? _pendingSignupUid;
  String? _pendingIdPhotoPath;
  DateTime? _pendingIdPhotoSubmittedAt;
  bool _pendingProfileSaveAttempted = false;
  bool _signupInProgress = false;

  bool get hasPendingUploadedIdPhoto => _pendingIdPhotoPath != null;

  /// Create Firebase account + insert a Supabase profile row.
  Future<AppUser> signUp({
    required String fullName,
    required String email,
    required String password,
    String? lastName,
    String? firstName,
    String? middleName,
    String? suffix,
    DateTime? birthdate,
    required String studentNumber,
    required String university,
    required String program,
    required String yearLevel,
    required bool declaredScholar,
    required String scholarshipName,
    required File idPhoto,
  }) async {
    if (declaredScholar && scholarshipName.trim().isEmpty) {
      throw ArgumentError('Enter the scholarship you already belong to.');
    }
    if (_signupInProgress) {
      throw StateError('A registration is already in progress.');
    }
    _signupInProgress = true;
    try {
      if (_pendingSignupUid == null) {
        _pendingSignupCompleter = Completer<void>();
        _pendingSignup = _pendingSignupCompleter!.future;
        final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        _pendingSignupUid = cred.user!.uid;
      }

      final firebaseUser = _auth.currentUser;
      if (firebaseUser == null || firebaseUser.uid != _pendingSignupUid) {
        throw StateError('The registration session has expired. Try again.');
      }

      if (_pendingIdPhotoPath == null) {
        _pendingIdPhotoPath = await _idPhotoService.upload(idPhoto);
        _pendingIdPhotoSubmittedAt = DateTime.now().toUtc();
      }

      final user = AppUser(
        id: firebaseUser.uid,
        fullName: fullName.trim(),
        lastName: lastName?.trim(),
        firstName: firstName?.trim(),
        middleName:
            middleName?.trim().isNotEmpty == true ? middleName!.trim() : null,
        suffix: suffix?.trim().isNotEmpty == true ? suffix!.trim() : null,
        birthdate: birthdate,
        email: firebaseUser.email ?? email.trim(),
        role: UserRole.scholar,
        studentNumber: studentNumber.trim(),
        university: university.trim(),
        program: program.trim(),
        yearLevel: yearLevel,
        declaredScholar: declaredScholar,
        scholarshipName: declaredScholar ? scholarshipName.trim() : '',
        verificationStatus: VerificationStatus.pending,
        isActive: false,
        idPhotoPath: _pendingIdPhotoPath,
        idPhotoSubmittedAt: _pendingIdPhotoSubmittedAt,
      );

      if (_pendingProfileSaveAttempted) {
        final existing =
            await _db.from('profiles').select().eq('id', user.id).maybeSingle();
        if (existing != null) {
          _finishPendingSignup();
          return AppUser.fromMap(existing);
        }
      }

      _pendingProfileSaveAttempted = true;
      await _db.from('profiles').insert({
        'id': user.id,
        'full_name': user.fullName,
        'last_name': lastName?.trim(),
        'first_name': firstName?.trim(),
        'middle_name':
            middleName?.trim().isNotEmpty == true ? middleName!.trim() : null,
        'suffix': suffix?.trim().isNotEmpty == true ? suffix!.trim() : null,
        'birthdate': birthdate == null
            ? null
            : DateFormat('yyyy-MM-dd').format(birthdate),
        'email': user.email,
        'role': 'scholar',
        'balance': 0,
        'student_number': user.studentNumber,
        'university': user.university,
        'program': user.program,
        'year_level': user.yearLevel,
        'declared_scholar': user.declaredScholar,
        'scholarship_name': user.scholarshipName,
        'verification_status': 'pending',
        'is_active': false,
        'id_photo_path': _pendingIdPhotoPath,
        'id_photo_submitted_at': _pendingIdPhotoSubmittedAt!.toIso8601String(),
      });
      _finishPendingSignup();
      return user;
    } catch (_) {
      if (_pendingIdPhotoPath == null && _pendingSignupUid != null) {
        final signupUid = _pendingSignupUid;
        if (_auth.currentUser?.uid == signupUid) {
          try {
            await _auth.currentUser!.delete();
          } catch (_) {
            await _auth.signOut();
          }
        }
        _finishPendingSignup();
      } else if (_pendingSignupUid == null) {
        _finishPendingSignup();
      }
      rethrow;
    } finally {
      _signupInProgress = false;
    }
  }

  void _finishPendingSignup() {
    final completer = _pendingSignupCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    _pendingSignup = null;
    _pendingSignupCompleter = null;
    _pendingSignupUid = null;
    _pendingIdPhotoPath = null;
    _pendingIdPhotoSubmittedAt = null;
    _pendingProfileSaveAttempted = false;
  }

  Future<AppUser?> currentAppUser() async {
    final u = _auth.currentUser;
    if (u == null) return null;
    return _loadProfile(u);
  }

  Future<AppUser> _loadProfile(User u) async {
    final pending = _pendingSignup;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
    final row =
        await _db.from('profiles').select().eq('id', u.uid).maybeSingle();
    if (row == null) {
      // The admin deleted this account (profile row is gone). Remove the
      // leftover Firebase login too so the email can register again, and
      // make sure nobody stays signed in on a removed account.
      try {
        await u.delete();
      } catch (_) {
        await _auth.signOut();
      }
      throw StateError('This account was removed by the administrator. '
          'You can register again if you need access.');
    }
    return AppUser.fromMap(row);
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found') rethrow;
    }
  }

  Future<void> signOut() => _auth.signOut();

  /// Human-readable message for common Firebase errors.
  String friendlyError(Object e) {
    if (e is FirebaseAuthException) {
      switch (e.code) {
        case 'user-not-found':
          return 'No account found for that email.';
        case 'wrong-password':
          return 'Incorrect password.';
        case 'email-already-in-use':
          return 'That email is already registered.';
        case 'weak-password':
          return 'Password must be at least 6 characters.';
        case 'invalid-email':
          return 'Please enter a valid email address.';
        case 'too-many-requests':
          return 'Too many requests. Please wait a while before trying again.';
        case 'network-request-failed':
          return 'Please check your internet connection and try again.';
        default:
          return e.message ?? 'Authentication failed.';
      }
    }
    // StateError / ArgumentError print as "Bad state: ..." / "Invalid
    // argument(s): ..."; show only the message to the user.
    if (e is StateError) return e.message;
    if (e is ArgumentError) return '${e.message}';
    return e.toString();
  }
}
