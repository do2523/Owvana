import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'store.dart';
import 'theme.dart';
import 'utils.dart';

const _avatarColors = [
  Color(0xFF0E7C7B),
  Color(0xFFC4583A),
  Color(0xFF24505C),
  Color(0xFF6B7A2E),
  Color(0xFFA8502A),
  Color(0xFFE0A93B),
  Color(0xFF2B7F9E),
];

/// same person always gets the same color
Color _colorFor(String name) =>
    _avatarColors[name.codeUnits.fold<int>(0, (a, b) => a + b) %
        _avatarColors.length];

class Avatar extends StatelessWidget {
  const Avatar({
    super.key,
    required this.name,
    this.size = 40,
    this.isYou = false,
  });
  final String name;
  final double size;
  final bool isYou;

  @override
  Widget build(BuildContext context) {
    final color = isYou ? _avatarColors[0] : _colorFor(name);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Text(
        initials(name),
        style: TextStyle(
          color: color == const Color(0xFFE0A93B)
              ? const Color(0xFF3D2F00)
              : Colors.white,
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// white rounded box used for every section
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.margin,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: lineSoft),
      ),
      child: child,
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class MutedText extends StatelessWidget {
  const MutedText(this.text, {super.key, this.size = 14, this.center = false});
  final String text;
  final double size;
  final bool center;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: center ? TextAlign.center : null,
    style: TextStyle(color: muted, fontSize: size, height: 1.4),
  );
}

class CategoryTag extends StatelessWidget {
  const CategoryTag({super.key, this.category});
  final Category? category;

  @override
  Widget build(BuildContext context) {
    final c = category;
    if (c == null) {
      return const Text('None', style: TextStyle(color: muted, fontSize: 12));
    }
    final color = hexColor(c.color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: tagBackground(color),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        c.name,
        style: TextStyle(
          color: tagForeground(color),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge(this.status, {super.key, this.label});
  final String status;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final (Color fg, Color bgc, String text) = switch (status) {
      'unpaid' => (errorRed, coralSoft, 'Unpaid'),
      'sent' => (amber, amberSoft, 'Sent'),
      'confirmed' => (green, greenSoft, 'Confirmed'),
      'disputed' => (errorRed, coralSoft, 'Disputed'),
      _ => (muted, lineSoft, 'Nothing owed'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgc,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label ?? text,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// confirmed (solid) then sent (lighter) bars, like the web's .progress
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.confirmedPct,
    this.sentPct = 0,
    this.height = 8,
  });
  final double confirmedPct;
  final double sentPct;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (_, box) => Stack(
            children: [
              Container(color: lineSoft),
              Container(
                width: box.maxWidth * (confirmedPct / 100).clamp(0, 1),
                color: green,
              ),
              Positioned(
                left: box.maxWidth * (confirmedPct / 100).clamp(0, 1),
                child: Container(
                  width: box.maxWidth * (sentPct / 100).clamp(0, 1),
                  height: height,
                  color: const Color(0xFFE0A93B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FormError extends StatelessWidget {
  const FormError(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            text,
            style: const TextStyle(
              color: errorRed,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        );
}

class FormStatus extends StatelessWidget {
  const FormStatus(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => text.isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(text, style: const TextStyle(color: green, fontSize: 14)),
        );
}

/// a labelled text field with consistent spacing
class Field extends StatelessWidget {
  const Field({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.keyboard,
    this.obscure = false,
    this.maxLength,
    this.formatters,
    this.onChanged,
    this.autofocus = false,
    this.prefix,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboard;
  final bool obscure;
  final int? maxLength;
  final List<TextInputFormatter>? formatters;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final String? prefix;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        obscureText: obscure,
        maxLength: maxLength,
        inputFormatters: formatters,
        onChanged: onChanged,
        autofocus: autofocus,
        autofillHints: autofillHints,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixText: prefix,
          counterText: '',
        ),
      ),
    );
  }
}

/// dropdown with the same look as the text fields
class Dropdown<T> extends StatelessWidget {
  const Dropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final String label;
  final T? value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = options.any((o) => o.$1 == value) ? value : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: DropdownButtonFormField<T>(
        initialValue: selected,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final o in options)
            DropdownMenuItem<T>(
              value: o.$1,
              child: Text(o.$2, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: options.isEmpty
            ? null
            : (v) => v == null ? null : onChanged(v),
      ),
    );
  }
}

class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist(this.password, {super.key});
  final String password;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          for (final rule in passwordRules)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(
                    rule.test(password)
                        ? Icons.check_circle
                        : Icons.circle_outlined,
                    size: 16,
                    color: rule.test(password) ? green : muted,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    rule.label,
                    style: TextStyle(
                      fontSize: 13,
                      color: rule.test(password) ? green : muted,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// bottom sheet with a form inside, used instead of the web's modals
Future<T?> showSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        20 + MediaQuery.of(ctx).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            builder(ctx),
          ],
        ),
      ),
    ),
  );
}

/// "are you sure" dialog. true when they confirm
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message, style: const TextStyle(color: muted)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(cancelLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: errorRed,
            minimumSize: const Size(64, 40),
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// banner shown when a change couldn't be saved. the screen has already gone back to what is saved
class SyncErrorBanner extends StatelessWidget {
  const SyncErrorBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<Store>();
    if (store.syncError.isEmpty) return const SizedBox.shrink();
    return Material(
      color: errorRed,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  store.syncError,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: store.dismissSyncError,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// full-screen message with an optional button, for loading and error states
class CenteredMessage extends StatelessWidget {
  const CenteredMessage({
    super.key,
    this.title,
    required this.message,
    this.action,
    this.onAction,
    this.loading = false,
  });
  final String? title;
  final String message;
  final String? action;
  final VoidCallback? onAction;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: CircularProgressIndicator(),
              ),
            if (title != null)
              Text(
                title!,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
            if (title != null) const SizedBox(height: 8),
            MutedText(message, center: true, size: 15),
            if (action != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}

/// gradient header for a group, stands in for the web's scene illustration
class SceneBanner extends StatelessWidget {
  const SceneBanner({
    super.key,
    required this.scene,
    required this.child,
    this.height,
    this.padding = const EdgeInsets.all(16),
  });
  final String scene;
  final Widget child;
  final double? height;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final style = sceneStyles[scene] ?? sceneStyles['beach']!;
    return Container(
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: style.colors,
        ),
      ),
      child: child,
    );
  }
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.light = false});
  final bool light;

  @override
  Widget build(BuildContext context) {
    final color = light ? Colors.white : ink;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: light ? Colors.white.withValues(alpha: 0.2) : teal,
            borderRadius: BorderRadius.circular(9),
          ),
          child: const Icon(Icons.location_on, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 8),
        Text(
          'Owvana',
          style: TextStyle(
            color: color,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
      ],
    );
  }
}
