import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsRole;

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../services/scholarship_catalog_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_icons.dart';
import '../widgets/signup_error_banner.dart';
import '../widgets/signup_progress.dart';
import '../widgets/widgets.dart';
import 'scholarship_details_screen.dart';
import 'signup_id_photo_screen.dart';
import 'selfie_flow_screen.dart';

String normalizeNamePart(String value) =>
    value.trim().replaceAll(RegExp(r'\s+'), ' ');

String composeFullName(
  String firstName,
  String? middleName,
  String lastName, {
  String? suffix,
}) {
  final first = normalizeNamePart(firstName);
  final middle = normalizeNamePart(middleName ?? '');
  final last = normalizeNamePart(lastName);
  final normalizedSuffix = normalizeNamePart(suffix ?? '');
  return [first, middle, last, normalizedSuffix]
      .where((part) => part.isNotEmpty)
      .join(' ');
}

bool isValidBirthdate(DateTime? birthdate, {DateTime? today}) {
  if (birthdate == null) return false;
  final date = DateUtils.dateOnly(birthdate);
  final latest = DateUtils.dateOnly(today ?? DateTime.now());
  return !date.isAfter(latest) && !date.isBefore(DateTime(1900, 1, 1));
}

String friendlySignUpError(
  Object error, {
  String? existingMessage,
}) {
  final code = error is FirebaseAuthException ? error.code.toLowerCase() : '';
  final errorText = [
    error.toString(),
    if (existingMessage != null) existingMessage,
  ].join(' ').toLowerCase();
  final details = '$code $errorText';

  final emailAlreadyUsed = code == 'email-already-in-use' ||
      (details.contains('email') &&
          [
            'already in use',
            'already registered',
            'duplicate',
            'exists',
            'taken'
          ].any(details.contains));
  if (emailAlreadyUsed) {
    return 'This email is already registered. Try logging in instead.';
  }

  if (error is SocketException ||
      error is TimeoutException ||
      code == 'network-request-failed' ||
      ['network', 'offline', 'connection', 'timed out', 'timeout']
          .any(details.contains)) {
    return 'No connection. Check your internet and try again.';
  }

  if (code == 'weak-password' ||
      code == 'invalid-password' ||
      (details.contains('password') &&
          ['weak', 'invalid', 'too short'].any(details.contains))) {
    return 'Password must be at least 6 characters.';
  }

  if (code == 'invalid-email' || details.contains('invalid email')) {
    return 'Please enter a valid email address.';
  }

  if (details.contains('invalid_birthdate') ||
      details.contains('invalid_name_part')) {
    return 'Please check your birthdate and name.';
  }

  if (error is FirebaseAuthException) {
    switch (code) {
      case 'user-not-found':
        return 'No account found for that email.';
      case 'wrong-password':
        return 'Incorrect password.';
      case 'too-many-requests':
        return 'Too many requests. Please wait a while before trying again.';
    }
  }

  if (error is ArgumentError &&
      details.contains('enter the scholarship you already belong to')) {
    return 'Enter the scholarship you already belong to.';
  }

  if (error is StateError &&
      details.contains('this account was removed by the administrator')) {
    return 'This account was removed by the administrator. '
        'You can register again if you need access.';
  }

  return 'We could not create your account. Please try again. '
      'If this keeps happening, contact the office.';
}

class SignupScreen extends StatefulWidget {
  final ScholarshipCatalogService? catalogService;
  final Future<XFile?> Function()? idPhotoPicker;

  const SignupScreen({
    super.key,
    this.catalogService,
    this.idPhotoPicker,
  });

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static const _yearLevels = [
    '1st Year College',
    '2nd Year College',
    '3rd Year College',
    '4th Year College',
    '5th Year College',
  ];

  static const _detailsFieldOrder = [
    'lastName',
    'firstName',
    'middleName',
    'suffix',
    'birthdate',
    'email',
    'password',
    'scholarshipName',
  ];
  static const _academicFieldOrder = [
    'studentNo',
    'university',
    'program',
    'yearLevel',
  ];
  static const _securityFieldOrder = [
    'confirmEmail',
    'confirm',
    'terms',
  ];

  final _lastName = TextEditingController();
  final _firstName = TextEditingController();
  final _middleName = TextEditingController();
  final _suffix = TextEditingController();
  final _birthdateController = TextEditingController();
  final _studentNo = TextEditingController();
  final _university = TextEditingController();
  final _program = TextEditingController();
  final _scholarshipName = TextEditingController();
  final _email = TextEditingController();
  final _confirmEmail = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _scrollController = ScrollController();
  final _fieldKeys = <String, GlobalKey>{
    for (final key in [
      ..._academicFieldOrder,
      ..._detailsFieldOrder,
      ..._securityFieldOrder,
    ])
      key: GlobalKey(),
  };

  String? _yearLevel;
  DateTime? _birthdate;
  bool _obscurePw = true;
  bool _obscureConfirm = true;
  bool _agreed = false;
  bool _catalogLoading = false;
  bool _catalogAttempted = false;
  bool _scholarshipTextFallback = false;
  bool _confirmEmailEdited = false;
  String? _serverError;
  int _step = 0;
  List<ScholarshipCatalogItem> _scholarshipPrograms = [];
  final Map<String, String> _fieldErrors = {};
  late final ScholarshipCatalogService _catalogService =
      widget.catalogService ?? ScholarshipCatalogService();

  @override
  void dispose() {
    _lastName.dispose();
    _firstName.dispose();
    _middleName.dispose();
    _suffix.dispose();
    _birthdateController.dispose();
    _studentNo.dispose();
    _university.dispose();
    _program.dispose();
    _scholarshipName.dispose();
    _email.dispose();
    _confirmEmail.dispose();
    _password.dispose();
    _confirm.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String? _validateAcademicDetails() {
    final errors = _academicErrors();
    if (errors.isNotEmpty) return 'Fill in all fields.';
    return null;
  }

  String? _validateDetails() {
    final errors = _detailsErrors();
    if (errors.isNotEmpty) return 'Fill in all fields.';
    return null;
  }

  Map<String, String> _detailsErrors() {
    final errors = <String, String>{};
    final lastName = normalizeNamePart(_lastName.text);
    final firstName = normalizeNamePart(_firstName.text);
    final middleName = normalizeNamePart(_middleName.text);
    final suffix = normalizeNamePart(_suffix.text);
    if (lastName.isEmpty || lastName.length > 60) {
      errors['lastName'] = 'Enter a last name (up to 60 characters).';
    }
    if (firstName.isEmpty || firstName.length > 60) {
      errors['firstName'] = 'Enter a first name (up to 60 characters).';
    }
    if (middleName.length > 60) {
      errors['middleName'] = 'Use at most 60 characters.';
    }
    if (suffix.length > 60) {
      errors['suffix'] = 'Use at most 60 characters.';
    }
    if (!isValidBirthdate(_birthdate)) {
      errors['birthdate'] = 'Enter a valid birthdate.';
    }
    if (_email.text.trim().isEmpty) {
      errors['email'] = 'This field is required.';
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
        .hasMatch(_email.text.trim())) {
      errors['email'] = 'Please enter a valid email address.';
    }
    if (_password.text.isEmpty) {
      errors['password'] = 'This field is required.';
    } else if (_password.text.length < 6) {
      errors['password'] = 'Password must be at least 6 characters.';
    }
    if (_scholarshipName.text.trim().isEmpty) {
      errors['scholarshipName'] = 'This field is required.';
    }
    return errors;
  }

  Map<String, String> _academicErrors() {
    final errors = <String, String>{};
    if (_studentNo.text.trim().isEmpty) {
      errors['studentNo'] = 'This field is required.';
    }
    if (_university.text.trim().isEmpty) {
      errors['university'] = 'This field is required.';
    }
    if (_program.text.trim().isEmpty) {
      errors['program'] = 'This field is required.';
    }
    if (_yearLevel == null) errors['yearLevel'] = 'Select your year level.';
    return errors;
  }

  Future<void> _pickBirthdate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final initialDate =
        _birthdate ?? DateTime(today.year - 18, today.month, today.day);
    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900, 1, 1),
      lastDate: today,
    );
    if (selected == null || !mounted) return;
    setState(() {
      _birthdate = DateUtils.dateOnly(selected);
      _birthdateController.text = DateFormat('MMM d, yyyy').format(_birthdate!);
      _fieldErrors.remove('birthdate');
      _serverError = null;
    });
  }

  String? _validateAccountSecurity() {
    if (_email.text.trim().isEmpty ||
        _confirmEmail.text.trim().isEmpty ||
        _password.text.isEmpty ||
        _confirm.text.isEmpty) {
      return 'Fill in all fields.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      return 'Please enter a valid email address.';
    }
    if (_password.text.length < 6) {
      return 'Password must be at least 6 characters.';
    }
    if (_password.text != _confirm.text) {
      return 'Passwords do not match.';
    }
    if (_emailConfirmationError() != null) {
      return 'Emails do not match.';
    }
    if (!_agreed) {
      return 'Please accept the Terms of Service and Privacy Policy.';
    }
    return null;
  }

  Map<String, String> _securityErrors() {
    final errors = <String, String>{};
    if (_email.text.trim().isEmpty) {
      errors['email'] = 'This field is required.';
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
        .hasMatch(_email.text.trim())) {
      errors['email'] = 'Please enter a valid email address.';
    }
    final confirmEmailError = _emailConfirmationError();
    if (confirmEmailError != null) {
      errors['confirmEmail'] = confirmEmailError;
    }
    if (_password.text.isEmpty) {
      errors['password'] = 'This field is required.';
    } else if (_password.text.length < 6) {
      errors['password'] = 'Password must be at least 6 characters.';
    }
    if (_confirm.text.isEmpty) {
      errors['confirm'] = 'This field is required.';
    } else if (_password.text != _confirm.text) {
      errors['confirm'] = 'Passwords do not match.';
    }
    if (!_agreed) {
      errors['terms'] =
          'Please accept the Terms of Service and Privacy Policy.';
    }
    return errors;
  }

  String? _emailConfirmationError() {
    if (_confirmEmail.text.trim().isEmpty) return 'This field is required.';
    if (_email.text.trim().toLowerCase() !=
        _confirmEmail.text.trim().toLowerCase()) {
      return 'Emails do not match.';
    }
    return null;
  }

  void _onConfirmEmailFocusChanged(bool hasFocus) {
    if (hasFocus || !_confirmEmailEdited) return;
    final error = _emailConfirmationError();
    if (_fieldErrors['confirmEmail'] == error) return;
    setState(() {
      if (error == null) {
        _fieldErrors.remove('confirmEmail');
      } else {
        _fieldErrors['confirmEmail'] = error;
      }
    });
  }

  void _continueToNextStep() {
    _clearServerError();
    final order = _step == 0 ? _detailsFieldOrder : _academicFieldOrder;
    final errors = _step == 0 ? _detailsErrors() : _academicErrors();
    final validationError =
        _step == 0 ? _validateDetails() : _validateAcademicDetails();
    if (validationError != null) {
      setState(() {
        _fieldErrors
          ..clear()
          ..addAll(errors);
      });
      _scrollToFirstError(order);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      for (final field in order) {
        _fieldErrors.remove(field);
      }
      _step += 1;
    });
    _scrollToTop();
  }

  void _returnToPreviousStep() {
    FocusScope.of(context).unfocus();
    setState(() {
      if (_step > 0) _step -= 1;
    });
    _scrollToTop();
  }

  void _scrollToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    });
  }

  void _scrollToFirstError(List<String> order) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final field in order) {
        if (_fieldErrors.containsKey(field)) {
          final fieldContext = _fieldKeys[field]?.currentContext;
          if (fieldContext != null) {
            Scrollable.ensureVisible(
              fieldContext,
              alignment: 0.12,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOut,
            );
          }
          return;
        }
      }
    });
  }

  void _onFieldChanged(String key) {
    setState(() {
      _serverError = null;
      _fieldErrors.remove(key);
      if (key == 'confirmEmail') {
        _confirmEmailEdited = true;
      } else if (key == 'email' && _confirmEmailEdited) {
        final emailError = _emailConfirmationError();
        if (emailError != null) {
          _fieldErrors['confirmEmail'] = emailError;
        } else {
          _fieldErrors.remove('confirmEmail');
        }
      }
      if (key == 'password') _fieldErrors.remove('confirm');
    });
  }

  void _clearFieldError(String key) {
    if (_fieldErrors.containsKey(key) || _serverError != null) {
      setState(() {
        _fieldErrors.remove(key);
        _serverError = null;
      });
    }
  }

  void _clearServerError() {
    if (_serverError != null) {
      setState(() => _serverError = null);
    }
  }

  Future<void> _showPolicySheet(String title) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => AppBottomSheet(
        title: title,
        child: Text(
          '$title text will be provided.',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: context.colors.textBody,
          ),
        ),
      ),
    );
  }

  Future<void> _continueToIdPhotoStep() async {
    _clearServerError();
    final error = _validateAccountSecurity();
    if (error != null) {
      final errors = _securityErrors();
      final detailsAreInvalid =
          errors.containsKey('email') || errors.containsKey('password');
      setState(() {
        _fieldErrors
          ..clear()
          ..addAll(errors);
        if (detailsAreInvalid) _step = 0;
      });
      _scrollToFirstError(
        detailsAreInvalid ? _detailsFieldOrder : _securityFieldOrder,
      );
      return;
    }
    _clearAllFieldErrors();
    FocusScope.of(context).unfocus();
    final state = context.read<AppState>();
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SignupIdPhotoScreen(
          canGoBack: () => !state.auth.hasPendingUploadedIdPhoto,
          canRetake: () => !state.auth.hasPendingUploadedIdPhoto,
          pickPhoto: widget.idPhotoPicker,
          onUsePhoto: _createAccountWithId,
        ),
      ),
    );
    if (submitted != true || !mounted) return;
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SelfieIntroScreen(onSubmitted: state.refreshProfile),
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<String?> _createAccountWithId(File idPhoto) async {
    _clearServerError();
    final auth = context.read<AppState>().auth;
    try {
      await auth.signUp(
        fullName: composeFullName(
          _firstName.text,
          _middleName.text,
          _lastName.text,
        ),
        email: _email.text,
        password: _password.text,
        lastName: normalizeNamePart(_lastName.text),
        firstName: normalizeNamePart(_firstName.text),
        middleName: normalizeNamePart(_middleName.text).isEmpty
            ? null
            : normalizeNamePart(_middleName.text),
        suffix: normalizeNamePart(_suffix.text).isEmpty
            ? null
            : normalizeNamePart(_suffix.text),
        birthdate: _birthdate!,
        studentNumber: _studentNo.text,
        university: _university.text,
        program: _program.text,
        yearLevel: _yearLevel!,
        declaredScholar: true,
        scholarshipName: _scholarshipName.text,
        idPhoto: idPhoto,
      );
      return null;
    } catch (error) {
      debugPrint('Sign up failed: $error');
      final existingMessage = auth.friendlyError(error);
      return friendlySignUpError(error, existingMessage: existingMessage);
    }
  }

  void _clearAllFieldErrors() {
    if (_fieldErrors.isNotEmpty) {
      setState(_fieldErrors.clear);
    }
  }

  TextStyle _label(BuildContext context) => GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: context.colors.textLabel,
      );

  InputDecoration _decoration(
    BuildContext context,
    String hint,
    IconData icon, {
    Widget? suffix,
    String? error,
    bool showPrefixIcon = true,
    bool selected = false,
  }) {
    final colors = context.colors;
    return InputDecoration(
      filled: true,
      fillColor: colors.surface,
      hintText: hint,
      hintStyle: GoogleFonts.inter(fontSize: 16, color: colors.hint),
      prefixIcon:
          showPrefixIcon ? Icon(icon, size: 20, color: colors.textBody) : null,
      prefixIconConstraints:
          showPrefixIcon ? const BoxConstraints(minWidth: 48) : null,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      errorText: error,
      errorStyle: GoogleFonts.inter(
        fontSize: 12,
        color: colors.errorBannerText,
      ),
      border: _border(selected ? colors.brand : colors.border, width: 1.5),
      enabledBorder:
          _border(selected ? colors.brand : colors.border, width: 1.5),
      focusedBorder: _border(colors.brand, width: 1.5),
      errorBorder: _border(colors.dangerText, width: 1.5),
      focusedErrorBorder: _border(colors.dangerText, width: 1.5),
    );
  }

  OutlineInputBorder _border(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );

  Widget _field(
    BuildContext context,
    String label,
    Widget input, {
    String? fieldKey,
    bool bottomPadding = true,
  }) =>
      Padding(
        key: fieldKey == null ? null : _fieldKeys[fieldKey],
        padding: EdgeInsets.only(bottom: bottomPadding ? 12 : 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _label(context),
            ),
            const SizedBox(height: 8),
            input,
          ],
        ),
      );

  Widget _text(
    BuildContext context,
    String label,
    String key,
    TextEditingController controller,
    String hint,
    IconData icon, {
    TextInputType? type,
    TextCapitalization capitalization = TextCapitalization.none,
    TextInputAction action = TextInputAction.next,
    bool obscure = false,
    Widget? suffix,
    Iterable<String>? autofillHints,
    bool bottomPadding = true,
  }) =>
      _field(
        context,
        label,
        AppTextField(
          controller: controller,
          keyboardType: type,
          textInputAction: action,
          textCapitalization: capitalization,
          obscureText: obscure,
          autofillHints: autofillHints,
          onChanged: (_) => _onFieldChanged(key),
          style: GoogleFonts.inter(
            fontSize: 16,
            color: context.colors.textPrimary,
          ),
          decoration: _decoration(
            context,
            hint,
            icon,
            error: _fieldErrors[key],
            suffix: suffix,
            showPrefixIcon: false,
          ),
        ),
        fieldKey: key,
        bottomPadding: bottomPadding,
      );

  Widget _detailsCard(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _text(
                context,
                'FIRST NAME',
                'firstName',
                _firstName,
                'First name',
                AppIcons.user,
                capitalization: TextCapitalization.words,
                bottomPadding: false,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _text(
                context,
                'LAST NAME',
                'lastName',
                _lastName,
                'Last name',
                AppIcons.user,
                capitalization: TextCapitalization.words,
                bottomPadding: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _text(
                context,
                'MIDDLE NAME',
                'middleName',
                _middleName,
                'Optional',
                AppIcons.user,
                capitalization: TextCapitalization.words,
                bottomPadding: false,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _text(
                context,
                'SUFFIX',
                'suffix',
                _suffix,
                'Optional',
                AppIcons.user,
                capitalization: TextCapitalization.words,
                bottomPadding: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _field(
          context,
          'BIRTHDATE',
          AppTextField(
            controller: _birthdateController,
            readOnly: true,
            onTap: _pickBirthdate,
            style: GoogleFonts.inter(
              fontSize: 16,
              color: context.colors.textPrimary,
            ),
            decoration: _decoration(
              context,
              'Select date',
              AppIcons.calendar,
              error: _fieldErrors['birthdate'],
              showPrefixIcon: false,
              suffix: Icon(
                AppIcons.chevronDown,
                size: 20,
                color: context.colors.receiptTextSecondary,
              ),
            ),
          ),
          fieldKey: 'birthdate',
        ),
        _text(
          context,
          'EMAIL',
          'email',
          _email,
          'name@email.com',
          AppIcons.mail,
          type: TextInputType.emailAddress,
        ),
        _text(
          context,
          'PASSWORD',
          'password',
          _password,
          'At least 8 characters',
          AppIcons.lock,
          obscure: _obscurePw,
          suffix: IconButton(
            tooltip: _obscurePw ? 'Show password' : 'Hide password',
            icon: Icon(
              _obscurePw ? AppIcons.eye : AppIcons.eyeOff,
              size: 20,
              color: context.colors.textBody,
            ),
            onPressed: () => setState(() => _obscurePw = !_obscurePw),
          ),
        ),
        _scholarshipField(context),
      ],
    );
  }

  Widget _academicCard(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _text(
          context,
          'Student Number',
          'studentNo',
          _studentNo,
          '20243771',
          AppIcons.idCard,
          type: TextInputType.number,
        ),
        _text(
          context,
          'University / College',
          'university',
          _university,
          'Urdaneta City University',
          AppIcons.school,
          capitalization: TextCapitalization.words,
        ),
        _text(
          context,
          'Program / Course',
          'program',
          _program,
          'B.S. Information Technology',
          AppIcons.book,
          capitalization: TextCapitalization.words,
        ),
        _field(
          context,
          'Year Level',
          DropdownButtonFormField<String>(
            initialValue: _yearLevel,
            isExpanded: true,
            icon: Icon(
              AppIcons.chevronDown,
              color: context.colors.textBody,
            ),
            style: GoogleFonts.inter(
              fontSize: 16,
              color: context.colors.textPrimary,
            ),
            decoration: _decoration(
              context,
              'Select year level',
              AppIcons.award,
              error: _fieldErrors['yearLevel'],
            ),
            items: _yearLevels
                .map((year) => DropdownMenuItem(
                      value: year,
                      child: Text(year, overflow: TextOverflow.ellipsis),
                    ))
                .toList(),
            onChanged: (value) {
              setState(() => _yearLevel = value);
              _clearFieldError('yearLevel');
            },
          ),
          fieldKey: 'yearLevel',
        ),
      ],
    );
  }

  Widget _scholarshipField(BuildContext context) {
    if (_scholarshipTextFallback) {
      return _text(
        context,
        'SCHOLARSHIP',
        'scholarshipName',
        _scholarshipName,
        'e.g. CHED Merit Scholarship',
        AppIcons.award,
        capitalization: TextCapitalization.words,
      );
    }

    return _field(
      context,
      'SCHOLARSHIP',
      InkWell(
        key: const ValueKey('scholarship-picker-field'),
        onTap: _catalogLoading ? null : _openScholarshipPicker,
        borderRadius: BorderRadius.circular(16),
        child: InputDecorator(
          decoration: _decoration(
            context,
            '',
            AppIcons.award,
            error: _fieldErrors['scholarshipName'],
            showPrefixIcon: false,
            selected: _scholarshipName.text.isNotEmpty,
            suffix: Icon(
              AppIcons.chevronDown,
              size: 18,
              color: _scholarshipName.text.isEmpty
                  ? context.colors.textBody
                  : context.colors.brand,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _catalogLoading
                      ? 'Loading scholarships...'
                      : _scholarshipName.text.isEmpty
                          ? 'Select your scholarship'
                          : _scholarshipName.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: _scholarshipName.text.isEmpty
                        ? FontWeight.w400
                        : FontWeight.w600,
                    color: _scholarshipName.text.isEmpty
                        ? context.colors.hint
                        : context.colors.receiptTextPrimary,
                  ),
                ),
              ),
              if (_catalogLoading)
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.colors.brand,
                  ),
                )
            ],
          ),
        ),
      ),
      fieldKey: 'scholarshipName',
    );
  }

  Future<void> _openScholarshipPicker() async {
    if (_catalogLoading) return;
    if (!_catalogAttempted) {
      setState(() => _catalogLoading = true);
      try {
        final programs = await _catalogService.list(includeInactive: false);
        if (!mounted) return;
        setState(() {
          _scholarshipPrograms = programs;
          _catalogAttempted = true;
          _scholarshipTextFallback = programs.isEmpty;
        });
      } catch (_) {
        if (!mounted) return;
        // Manual entry remains available if the catalog cannot be loaded.
        setState(() {
          _catalogAttempted = true;
          _scholarshipTextFallback = true;
        });
      } finally {
        if (mounted) setState(() => _catalogLoading = false);
      }
    }

    if (!mounted || _scholarshipTextFallback) return;
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x80121F33),
      builder: (_) => _ScholarshipPickerSheet(
        programs: _scholarshipPrograms,
        selectedName: _scholarshipName.text,
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _scholarshipName.text = selected;
      _fieldErrors.remove('scholarshipName');
      _serverError = null;
    });
  }

  Widget _securityCard(BuildContext context) {
    final confirmError = _fieldErrors['confirm'] ??
        (_confirm.text.isNotEmpty && _password.text != _confirm.text
            ? 'Passwords do not match.'
            : null);
    return AppCard(
      padding: const EdgeInsets.all(16),
      radius: 22,
      shadow: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Focus(
            onFocusChange: _onConfirmEmailFocusChanged,
            child: _text(
              context,
              'Confirm email',
              'confirmEmail',
              _confirmEmail,
              'Re-enter your school email',
              AppIcons.mail,
              type: TextInputType.emailAddress,
              autofillHints: const [],
            ),
          ),
          _field(
            context,
            'Confirm Password',
            AppTextField(
              controller: _confirm,
              obscureText: _obscureConfirm,
              textInputAction: TextInputAction.done,
              onChanged: (_) => _onFieldChanged('confirm'),
              style: GoogleFonts.inter(
                fontSize: 16,
                color: context.colors.textPrimary,
              ),
              decoration: _decoration(
                context,
                'Re-enter password',
                AppIcons.lock,
                error: confirmError,
                suffix: IconButton(
                  tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscureConfirm ? AppIcons.eye : AppIcons.eyeOff,
                    size: 20,
                    color: context.colors.textBody,
                  ),
                  onPressed: () => setState(
                    () => _obscureConfirm = !_obscureConfirm,
                  ),
                ),
              ),
            ),
            fieldKey: 'confirm',
            bottomPadding: false,
          ),
        ],
      ),
    );
  }

  Widget _terms(BuildContext context) {
    final colors = context.colors;
    return Column(
      key: _fieldKeys['terms'],
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: Checkbox(
                value: _agreed,
                activeColor: colors.brand,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
                side: BorderSide(color: colors.brand, width: 1.5),
                onChanged: (value) {
                  setState(() => _agreed = value ?? false);
                  _clearFieldError('terms');
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Wrap(
                  children: [
                    Text(
                      'I agree to the Scholar Wallet ',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 1.5,
                        color: colors.textBody,
                      ),
                    ),
                    InkWell(
                      onTap: () => _showPolicySheet('Terms of Service'),
                      child: Text(
                        'Terms of Service',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: colors.brand,
                        ),
                      ),
                    ),
                    Text(
                      ' and ',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 1.5,
                        color: colors.textBody,
                      ),
                    ),
                    InkWell(
                      onTap: () => _showPolicySheet('Privacy Policy'),
                      child: Text(
                        'Privacy Policy',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: colors.brand,
                        ),
                      ),
                    ),
                    Text(
                      ' for financial disbursement.',
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        height: 1.5,
                        color: colors.textBody,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (_fieldErrors['terms'] != null)
          Padding(
            padding: const EdgeInsets.only(left: 40, top: 4),
            child: Text(
              _fieldErrors['terms']!,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: colors.dangerText,
              ),
            ),
          ),
      ],
    );
  }

  Widget _progress(BuildContext context) {
    const stepNames = [
      'Your details',
      'Academic details',
      'Account security',
    ];
    return SignupProgress(step: _step + 1, label: stepNames[_step]);
  }

  Widget _screenHeading(BuildContext context) {
    final colors = context.colors;
    final title = _step == 1 ? 'Academic details' : 'Secure your account';
    final subtitle = _step == 1
        ? 'Add your school information to complete your student profile.'
        : 'Confirm your account details and accept the terms to finish signing up.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            height: 1.15,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: GoogleFonts.inter(
            fontSize: 14,
            height: 1.5,
            color: colors.textBody,
          ),
        ),
      ],
    );
  }

  Widget _bottomBar(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, _step == 0 ? 28 : 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_serverError != null) ...[
            SignupErrorBanner(_serverError!),
            const SizedBox(height: 16),
          ],
          PrimaryButton(
            label: 'Continue',
            onPressed: _step < 2 ? _continueToNextStep : _continueToIdPhotoStep,
            loading: false,
            minHeight: 56,
            borderRadius: 18,
            fontSize: _step == 0 ? 16 : null,
          ),
          if (_step == 2) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Already have an account? ',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: colors.textBody,
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.pop(context),
                  child: Text(
                    'Sign In',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: colors.brand,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context) {
    final colors = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
      child: Row(
        children: [
          Material(
            color: colors.surface,
            shape: CircleBorder(
              side: BorderSide(color: colors.borderSoft),
            ),
            child: IconButton(
              onPressed: () {
                if (_step > 0) {
                  _returnToPreviousStep();
                } else {
                  Navigator.pop(context);
                }
              },
              tooltip: 'Back',
              constraints: const BoxConstraints.tightFor(
                width: 44,
                height: 44,
              ),
              padding: EdgeInsets.zero,
              icon: Icon(AppIcons.back, color: colors.textPrimary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 44),
              child: Text(
                'Create account',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _step > 0) _returnToPreviousStep();
      },
      child: Scaffold(
        backgroundColor: colors.background,
        body: SafeArea(
          child: Column(
            children: [
              _topBar(context),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _progress(context),
                      SizedBox(height: _step == 0 ? 14 : 28),
                      if (_step != 0) ...[
                        _screenHeading(context),
                        const SizedBox(height: 20),
                      ],
                      if (_step == 0)
                        _detailsCard(context)
                      else if (_step == 1)
                        _academicCard(context)
                      else ...[
                        _securityCard(context),
                        const SizedBox(height: 18),
                        _terms(context),
                      ],
                    ],
                  ),
                ),
              ),
              _bottomBar(context),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScholarshipPickerSheet extends StatefulWidget {
  final List<ScholarshipCatalogItem> programs;
  final String selectedName;

  const _ScholarshipPickerSheet({
    required this.programs,
    required this.selectedName,
  });

  @override
  State<_ScholarshipPickerSheet> createState() =>
      _ScholarshipPickerSheetState();
}

class _ScholarshipPickerSheetState extends State<_ScholarshipPickerSheet> {
  String? _selectedName;

  @override
  void initState() {
    super.initState();
    if (widget.programs.any((program) => program.name == widget.selectedName)) {
      _selectedName = widget.selectedName;
    }
  }

  Widget _option(ScholarshipCatalogItem program) {
    final selected = _selectedName == program.name;
    Future<void> openDetails() async {
      final selectedName = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => ScholarshipDetailsScreen(program: program),
        ),
      );
      if (selectedName != null && mounted) {
        setState(() => _selectedName = selectedName);
      }
    }

    return Semantics(
      key: ValueKey('scholarship-option-${program.id}'),
      container: true,
      label: program.name,
      checked: selected,
      inMutuallyExclusiveGroup: true,
      onTap: openDetails,
      child: ExcludeSemantics(
        child: Material(
          color: selected ? const Color(0xFFE8F0FB) : context.colors.surface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: openDetails,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected
                      ? const Color(0xFF1E5AA8)
                      : const Color(0xFFD5DCE7),
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? const Color(0xFF1E5AA8)
                          : Colors.transparent,
                      border: selected
                          ? null
                          : Border.all(
                              color: const Color(0xFFB8C3D4),
                              width: 2,
                            ),
                    ),
                    alignment: Alignment.center,
                    child: selected
                        ? const Icon(
                            AppIcons.check,
                            color: Colors.white,
                            size: 14,
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      program.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? const Color(0xFF174A8C)
                            : const Color(0xFF1B2433),
                        fontSize: 15,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasSelection = _selectedName != null;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .85,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(28),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x2E121F33),
              offset: Offset(0, -8),
              blurRadius: 30,
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD5DCE7),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Choose your scholarship',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pick the one you already belong to.',
                  style: TextStyle(
                    color: colors.textBody,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                Flexible(
                  child: Semantics(
                    container: true,
                    label: 'Scholarship options',
                    role: SemanticsRole.radioGroup,
                    explicitChildNodes: true,
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: widget.programs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          _option(widget.programs[index]),
                    ),
                  ),
                ),
                if (!hasSelection) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Select one to continue.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFF5B6678),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else
                  const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Done',
                  onPressed: () => Navigator.pop(context, _selectedName),
                  minHeight: 56,
                  borderRadius: 18,
                  backgroundColor: hasSelection
                      ? const Color(0xFF1E5AA8)
                      : const Color(0xFFC9D3E3),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: const Color(0xFFC9D3E3),
                  disabledForegroundColor: Colors.white,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
