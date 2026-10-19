import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';

/// Short floating message — the Flutter stand-in for the Kotlin app's toasts.
void showToast(BuildContext context, String message, {bool long = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      duration: Duration(milliseconds: long ? 3500 : 2000),
    ));
}

/// A white rounded card with a hairline border.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.color = Colors.white,
    this.borderColor = AppColors.lineSoft,
    this.radius = 16,
    this.shadow = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final double radius;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: r,
        border: Border.all(color: borderColor),
        boxShadow: shadow
            ? const [BoxShadow(color: Color(0x0A0F172A), blurRadius: 14, offset: Offset(0, 4))]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: r,
        child: InkWell(
          borderRadius: r,
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Small all-caps heading above a group of cards.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.icon, this.trailing, this.color = AppColors.faint});

  final String text;
  final IconData? icon;
  final Widget? trailing;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Row(children: [
        if (icon != null) ...[Icon(icon, size: 15, color: color), const SizedBox(width: 6)],
        Expanded(
          child: Text(
            text.toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: color),
          ),
        ),
        ?trailing,
      ]),
    );
  }
}

/// Coloured pill for a status or tag.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.background, this.icon, this.fontSize = 10});

  final String text;
  final Color color;
  final Color? background;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: fontSize + 2, color: color), const SizedBox(width: 3)],
        Text(text, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w800, color: color, letterSpacing: 0.3)),
      ]),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) => Pill(status.toUpperCase(), color: AppColors.forStatus(status));
}

/// Centered illustration + message for an empty list.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle, this.action});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 72,
          height: 72,
          decoration: const BoxDecoration(color: AppColors.indigoSoft, shape: BoxShape.circle),
          child: Icon(icon, size: 34, color: AppColors.indigo),
        ),
        const SizedBox(height: 14),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.charcoal)),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
        ],
        if (action != null) ...[const SizedBox(height: 16), action!],
      ]),
    );
  }
}

/// Round tinted icon used at the start of list rows.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, this.color = AppColors.indigo, this.size = 40, this.iconSize});

  final IconData icon;
  final Color color;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(size * 0.32)),
      child: Icon(icon, color: color, size: iconSize ?? size * 0.5),
    );
  }
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.text, {super.key, this.size = 40, this.color = AppColors.indigo});

  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.25)!]),
        shape: BoxShape.circle,
      ),
      child: Text(text,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: size * 0.36)),
    );
  }
}

/// Text field with the app's look and a few common presets.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.controller,
    required this.label,
    this.hint,
    this.icon,
    this.keyboardType,
    this.maxLines = 1,
    this.minLines,
    this.onChanged,
    this.enabled = true,
    this.obscure = false,
    this.suffix,
    this.digitsOnly = false,
    this.maxLength,
    this.decimal = false,
    this.textCapitalization = TextCapitalization.none,
    this.errorText,
    this.helperText,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
    this.prefixText,
  });

  final TextEditingController? controller;
  final String label;
  final String? hint;
  final IconData? icon;
  final TextInputType? keyboardType;
  final int maxLines;
  final int? minLines;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool obscure;
  final Widget? suffix;
  final bool digitsOnly;
  final int? maxLength;
  final bool decimal;
  final TextCapitalization textCapitalization;
  final String? errorText;
  final String? helperText;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final String? prefixText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      enabled: enabled,
      obscureText: obscure,
      autofocus: autofocus,
      maxLines: obscure ? 1 : maxLines,
      minLines: minLines,
      textCapitalization: textCapitalization,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      keyboardType: keyboardType ??
          (digitsOnly
              ? TextInputType.number
              : decimal
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : null),
      inputFormatters: [
        if (digitsOnly) FilteringTextInputFormatter.digitsOnly,
        if (decimal) FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
        if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
      ],
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon, size: 19, color: AppColors.indigo),
        suffixIcon: suffix,
        errorText: errorText,
        helperText: helperText,
        prefixText: prefixText,
      ),
    );
  }
}

/// A dropdown that says *why* it is disabled, so a Type → Brand → Model chain explains itself.
class AppDropdown extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onChanged,
    this.disabledHint,
    this.icon,
    this.displayFor,
  });

  final String label;
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;
  final String? disabledHint;
  final IconData? icon;
  final String Function(String)? displayFor;

  @override
  Widget build(BuildContext context) {
    final enabled = disabledHint == null && options.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: !enabled
            ? null
            : () async {
                final picked = await showModalBottomSheet<String>(
                  context: context,
                  isScrollControlled: true,
                  builder: (ctx) => _PickerSheet(title: label.replaceAll('*', '').trim(), options: options, selected: value, displayFor: displayFor),
                );
                if (picked != null) onChanged(picked);
              },
        child: InputDecorator(
          isEmpty: value.isEmpty,
          decoration: InputDecoration(
            labelText: label,
            enabled: enabled,
            prefixIcon: icon == null ? null : Icon(icon, size: 19, color: enabled ? AppColors.indigo : AppColors.faint),
            suffixIcon: Icon(Icons.keyboard_arrow_down_rounded, color: enabled ? AppColors.indigo : AppColors.line),
            fillColor: enabled ? Colors.white : const Color(0xFFF8FAFC),
          ),
          child: Text(
            value.isEmpty ? '' : (displayFor?.call(value) ?? value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink),
          ),
        ),
      ),
      if (disabledHint != null)
        Padding(
          padding: const EdgeInsets.only(left: 6, top: 4),
          child: Text(disabledHint!, style: const TextStyle(fontSize: 11, color: AppColors.faint)),
        ),
    ]);
  }
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({required this.title, required this.options, required this.selected, this.displayFor});

  final String title;
  final List<String> options;
  final String selected;
  final String Function(String)? displayFor;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _query.isEmpty
        ? widget.options
        : widget.options.where((o) => (widget.displayFor?.call(o) ?? o).toLowerCase().contains(_query.toLowerCase())).toList();
    final showSearch = widget.options.length > 8;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(widget.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          if (showSearch)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + MediaQuery.viewInsetsOf(context).bottom * 0),
              child: TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search_rounded), hintText: 'Search'),
              ),
            ),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final o = filtered[i];
                final selected = o == widget.selected;
                return ListTile(
                  title: Text(widget.displayFor?.call(o) ?? o,
                      style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w500, color: selected ? AppColors.indigo : null)),
                  trailing: selected ? const Icon(Icons.check_circle_rounded, color: AppColors.indigo) : null,
                  onTap: () => Navigator.pop(context, o),
                );
              },
            ),
          ),
          SizedBox(height: MediaQuery.viewInsetsOf(context).bottom),
        ]),
      ),
    );
  }
}

/// Yes/no confirmation. Returns true when confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
  IconData? icon,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: icon == null
          ? null
          : IconBadge(icon, color: destructive ? AppColors.red : AppColors.indigo, size: 48),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      content: Text(message, style: const TextStyle(color: AppColors.muted, height: 1.4)),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel))),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: destructive ? FilledButton.styleFrom(backgroundColor: AppColors.red) : null,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(confirmLabel),
            ),
          ),
        ]),
      ],
    ),
  );
  return ok ?? false;
}

/// Sheet scaffold: title, scrollable body, sticky action row, keyboard-aware.
class SheetScaffold extends StatelessWidget {
  const SheetScaffold({super.key, required this.title, this.subtitle, required this.children, this.actions});

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? actions;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: AppColors.ink)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ],
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _spaced(children, 12)),
            ),
          ),
          if (actions != null)
            SafeArea(
              top: false,
              child: Padding(padding: const EdgeInsets.fromLTRB(20, 4, 20, 14), child: actions),
            ),
        ]),
      ),
    );
  }
}

List<Widget> _spaced(List<Widget> items, double gap) {
  final out = <Widget>[];
  for (var i = 0; i < items.length; i++) {
    if (i > 0) out.add(SizedBox(height: gap));
    out.add(items[i]);
  }
  return out;
}

/// Inserts a gap between widgets in a column.
List<Widget> spaced(List<Widget> items, [double gap = 12]) => _spaced(items, gap);

Future<T?> showAppSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: builder,
    );

/// Segmented selector built from chips — used for tabs inside cards and filters.
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({super.key, required this.options, required this.selected, required this.onSelected, required this.labelFor});

  final List<T> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final String Function(T) labelFor;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final o in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _Capsule(label: labelFor(o), selected: o == selected, onTap: () => onSelected(o)),
            ),
        ],
      ),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected ? AppColors.indigo : Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: selected ? AppColors.indigo : AppColors.line),
        boxShadow: selected ? const [BoxShadow(color: Color(0x334F46E5), blurRadius: 10, offset: Offset(0, 3))] : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(label,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: selected ? Colors.white : AppColors.muted)),
          ),
        ),
      ),
    );
  }
}

/// Inline amber notice.
class NoticeBanner extends StatelessWidget {
  const NoticeBanner(this.message, {super.key, this.icon = Icons.info_outline_rounded, this.color = AppColors.amberDark, this.background = AppColors.amberSoft});

  final String message;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: TextStyle(fontSize: 12.5, color: color, fontWeight: FontWeight.w600, height: 1.35))),
      ]),
    );
  }
}

/// Error text in red, used under forms.
class FormError extends StatelessWidget {
  const FormError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    if (message.isEmpty) return const SizedBox.shrink();
    return Row(children: [
      const Icon(Icons.error_outline_rounded, color: AppColors.red, size: 16),
      const SizedBox(width: 6),
      Expanded(child: Text(message, style: const TextStyle(color: AppColors.red, fontSize: 12.5, fontWeight: FontWeight.w700))),
    ]);
  }
}

/// Toggle row with title, subtitle and a switch.
class SwitchRow extends StatelessWidget {
  const SwitchRow({super.key, required this.title, this.subtitle, required this.value, required this.onChanged, this.icon});

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          if (icon != null) ...[IconBadge(icon!, size: 36), const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.ink)),
              if (subtitle != null)
                Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.muted, height: 1.3)),
            ]),
          ),
          Switch(value: value, onChanged: onChanged),
        ]),
      ),
    );
  }
}

/// Primary action button with a busy spinner.
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.onPressed, this.busy = false, this.icon, this.color});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: color == null ? null : FilledButton.styleFrom(backgroundColor: color),
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
          : Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ]),
    );
  }
}
