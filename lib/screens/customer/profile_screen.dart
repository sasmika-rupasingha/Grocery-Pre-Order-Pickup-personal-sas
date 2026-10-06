import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/customer_theme.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../../services/customer_store.dart';
import '../auth/auth_widgets.dart';
import '../auth/welcome_screen.dart' show DemoModeNote;
import '../shop_owner/widgets/dialogs.dart';
import '../shop_owner/widgets/photo_picker.dart';
import '../shop_owner/widgets/product_image.dart';
import 'customer_nav.dart';
import 'widgets/common.dart';

/// "About me" (the Profile tab).
///
/// Follows the Figma screen: Personal Details, Change Password, "Save
/// settings" and the red "Logout". The email is shown but cannot be edited
/// here, because it is the login name (NFR-03).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.nav});

  final CustomerNav nav;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static final RegExp _phonePattern = RegExp(r'^\+?[0-9]{9,12}$');

  final GlobalKey<FormState> _detailsForm = GlobalKey<FormState>();
  final GlobalKey<FormState> _passwordForm = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  /// The saved values the fields were last filled from.
  String _loadedName = '';
  String _loadedPhone = '';
  bool _changingPassword = false;

  CustomerNav get _nav => widget.nav;
  CustomerStore get _store => widget.nav.store;

  @override
  void initState() {
    super.initState();
    _fill(_store.user);
    _store.addListener(_onStoreChanged);
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    _name.dispose();
    _phone.dispose();
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _fill(AppUser user) {
    _loadedName = user.fullName;
    _loadedPhone = user.phoneNumber;
    _name.text = user.fullName;
    _phone.text = user.phoneNumber;
  }

  /// When the saved profile changes and the customer has not typed
  /// anything, the fields follow it.
  void _onStoreChanged() {
    final user = _store.user;
    final untouched = _name.text == _loadedName && _phone.text == _loadedPhone;
    final changed =
        user.fullName != _loadedName || user.phoneNumber != _loadedPhone;
    if (untouched && changed) _fill(user);
  }

  bool get _dirty =>
      _name.text.trim() != _loadedName.trim() ||
      _phone.text.trim() != _loadedPhone.trim();

  Future<void> _saveDetails() async {
    FocusScope.of(context).unfocus();
    if (!(_detailsForm.currentState?.validate() ?? false)) return;
    final updated = _store.user.copyWith(
      fullName: _name.text.trim(),
      phoneNumber: _phone.text.trim(),
    );
    final saved = await _nav.actions.saveProfile(context, updated);
    if (saved && mounted) setState(() => _fill(updated));
  }

  Future<void> _changePhoto() async {
    final user = _store.user;
    final choice = await choosePhoto(
      context,
      canRemove: user.photoUrl != null && user.photoUrl!.isNotEmpty,
    );
    if (choice == null || !mounted) return;
    await _nav.actions.saveProfile(
      context,
      choice.removed
          ? user.copyWith(removePhoto: true)
          : user.copyWith(photoUrl: choice.dataUri),
    );
  }

  Future<void> _changePassword() async {
    if (_changingPassword) return;
    FocusScope.of(context).unfocus();
    if (!(_passwordForm.currentState?.validate() ?? false)) return;
    final messenger = ScaffoldMessenger.of(context);

    setState(() => _changingPassword = true);
    try {
      await _nav.session.auth.changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      _current.clear();
      _next.clear();
      _confirm.clear();
      showAppMessage(messenger, 'Your password was changed.');
    } on AuthFailure catch (failure) {
      showAppMessage(messenger, failure.message, isError: true);
    } catch (error) {
      debugPrint('changePassword failed: $error');
      showAppMessage(
        messenger,
        'Could not change the password. Try again.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _changingPassword = false);
    }
  }

  Future<void> _logout() async {
    final cartCount = _store.cartCount;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Log out?',
      message: cartCount == 0
          ? 'You will need your email and password to log in again.'
          : 'Your cart is saved for when you log in again.',
      confirmLabel: 'Log Out',
      destructive: true,
    );
    if (confirmed) await _nav.session.signOut();
  }

  String? _validatePhone(String? value) {
    final digits = (value ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (digits.isEmpty) return 'Enter your phone number';
    if (!_phonePattern.hasMatch(digits)) return 'Enter a valid phone number';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CColors.background,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('About me', style: CText.poppins(20, FontWeight.w500)),
        actions: [
          ListenableBuilder(
            listenable: _store,
            builder: (context, child) {
              final unread = _store.unreadNotificationCount;
              return IconButton(
                tooltip: 'Notifications',
                onPressed: () => _nav.openNotifications(context),
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text(unread > 9 ? '9+' : '$unread'),
                  backgroundColor: CColors.danger,
                  child: const Icon(Icons.notifications_none),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: _store,
        builder: (context, child) {
          final user = _store.user;
          final saving = _store.isBusy('profile');
          const gap = SizedBox(height: 8);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Center(child: _Avatar(user: user, onTap: _changePhoto)),
              const SizedBox(height: 8),
              Text(
                user.fullName.isEmpty ? 'Customer' : user.fullName,
                textAlign: TextAlign.center,
                style: CText.section,
              ),
              Text(
                user.email,
                textAlign: TextAlign.center,
                style: CText.caption,
              ),
              if (_store.isDemo) ...[
                const SizedBox(height: 12),
                const DemoModeNote(),
              ],
              const SizedBox(height: 20),
              Text('Personal Details', style: CText.section),
              gap,
              Form(
                key: _detailsForm,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _name,
                      style: CText.field,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [LengthLimitingTextInputFormatter(60)],
                      onChanged: (_) => setState(() {}),
                      validator: (value) =>
                          (value == null || value.trim().isEmpty)
                              ? 'Enter your name'
                              : null,
                      decoration: CDecor.field(
                        hint: 'Full name',
                        icon: Icons.person_outline,
                      ),
                    ),
                    gap,
                    TextFormField(
                      initialValue: user.email,
                      key: ValueKey('email_${user.email}'),
                      readOnly: true,
                      enableInteractiveSelection: false,
                      style: CText.field.copyWith(color: CColors.textGrey),
                      decoration: CDecor.field(
                        hint: 'Email address',
                        icon: Icons.mail_outline,
                        suffix: const Tooltip(
                          message: 'Your email is your login name and '
                              'cannot be changed here',
                          child: Icon(
                            Icons.lock_outline,
                            size: 18,
                            color: CColors.textGrey,
                          ),
                        ),
                      ),
                    ),
                    gap,
                    TextFormField(
                      controller: _phone,
                      style: CText.field,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
                        LengthLimitingTextInputFormatter(16),
                      ],
                      onChanged: (_) => setState(() {}),
                      validator: _validatePhone,
                      decoration: CDecor.field(
                        hint: 'Phone number',
                        icon: Icons.phone_outlined,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              GradientButton(
                label: 'Save settings',
                busy: saving,
                onPressed: _dirty ? _saveDetails : null,
              ),
              const SizedBox(height: 24),
              Text('Change Password', style: CText.section),
              gap,
              Form(
                key: _passwordForm,
                child: Column(
                  children: [
                    PasswordField(
                      controller: _current,
                      hint: 'Current password',
                      textInputAction: TextInputAction.next,
                      validator: (value) => (value == null || value.isEmpty)
                          ? 'Enter your current password'
                          : null,
                    ),
                    gap,
                    PasswordField(
                      controller: _next,
                      hint: 'New password',
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      validator: (value) {
                        if (value == null ||
                            value.length < kMinPasswordLength) {
                          return 'Use at least $kMinPasswordLength '
                              'characters';
                        }
                        if (value == _current.text) {
                          return 'Choose a password different from the '
                              'current one';
                        }
                        return null;
                      },
                    ),
                    gap,
                    PasswordField(
                      controller: _confirm,
                      hint: 'Confirm password',
                      autofillHints: const [AutofillHints.newPassword],
                      onSubmitted: _changePassword,
                      validator: (value) => value != _next.text
                          ? 'The two new passwords do not match'
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SoftButton(
                label: _changingPassword ? 'Changing...' : 'Change password',
                icon: Icons.lock_reset,
                onPressed: _changingPassword ? null : _changePassword,
              ),
              const SizedBox(height: 28),
              Center(
                child: SizedBox(
                  width: 240,
                  child: GradientButton(
                    label: 'Logout',
                    icon: Icons.logout,
                    gradient: CColors.logoutGradient,
                    onPressed: _logout,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The customer's photo, or their initials, with a small camera button.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.user, required this.onTap});

  final AppUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = user.photoUrl;
    final hasPhoto = photo != null && photo.isNotEmpty;

    return Semantics(
      button: true,
      label: hasPhoto ? 'Change your photo' : 'Add a photo',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 52,
        child: SizedBox(
          width: 96,
          height: 96,
          child: Stack(
            children: [
              Positioned.fill(
                child: hasPhoto
                    ? ClipOval(
                        child: ProductImage(
                          imageUrl: photo,
                          iconSize: 40,
                          placeholderIcon: Icons.person_outline,
                        ),
                      )
                    : DecoratedBox(
                        decoration: const BoxDecoration(
                          color: CColors.tint,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            user.initials,
                            style: CText.poppins(
                              32,
                              FontWeight.w700,
                              color: CColors.deepGreen,
                            ),
                          ),
                        ),
                      ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: CColors.primaryDark,
                    shape: BoxShape.circle,
                    border: Border.all(color: CColors.surface, width: 2),
                  ),
                  child: const Icon(
                    Icons.photo_camera_outlined,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
