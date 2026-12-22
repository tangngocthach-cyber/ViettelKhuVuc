import 'package:flutter/material.dart';

/// Chỉ trả về màu khi người dùng xác nhận. Màu chủ đề luôn đục.
Future<Color?> pickStudioColor(BuildContext context, Color initial) {
  return showDialog<Color>(
    context: context,
    builder: (_) => _ColorDialog(initial.withAlpha(255)),
  );
}

class _ColorDialog extends StatefulWidget {
  const _ColorDialog(this.initial);

  final Color initial;

  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  static final _hexPattern = RegExp(r'^#?([0-9a-fA-F]{6})$');
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  late final _hex = TextEditingController(text: _format(widget.initial));
  bool _invalid = false;

  String _format(Color color) {
    final digits = (color.toARGB32() & 0xffffff)
        .toRadixString(16)
        .padLeft(6, '0');
    return '#${digits.toUpperCase()}';
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _readHex(String input) {
    final digits = _hexPattern.firstMatch(input.trim())?.group(1);
    setState(() {
      _invalid = digits == null;
      if (digits == null) return;
      final color = Color(0xff000000 | int.parse(digits, radix: 16));
      final hsv = HSVColor.fromColor(color);
      // Giữ sắc độ khi chuyển từ xám về màu bằng thanh bão hòa.
      _hsv = hsv.saturation == 0 ? hsv.withHue(_hsv.hue) : hsv;
    });
  }

  void _adjust(HSVColor value) {
    setState(() {
      _hsv = value;
      _invalid = false;
      final text = _format(value.toColor());
      _hex.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  Widget _swatch(String label, Color color) {
    final ink = color.computeLuminance() > .179 ? Colors.black : Colors.white;
    return Expanded(
      child: ColoredBox(
        color: color,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Text(
            label,
            semanticsLabel: '$label, ${_format(color)}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: ink),
          ),
        ),
      ),
    );
  }

  Widget _slider({
    required String label,
    required double value,
    required double max,
    required String unit,
    required List<Color> colors,
    required ValueChanged<double> onChanged,
  }) {
    String display(double number) => '${number.round()}$unit';
    final theme = Theme.of(context);
    return Semantics(
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
                Text(display(value), style: theme.textTheme.labelMedium),
              ],
            ),
          ),
          SliderTheme(
            data: theme.sliderTheme.copyWith(
              trackHeight: 10,
              trackShape: _SpectrumTrack(
                colors,
                theme.colorScheme.outlineVariant,
              ),
              thumbColor: theme.colorScheme.primary,
            ),
            child: Slider(
              value: value,
              max: max,
              semanticFormatterCallback: display,
              onChangeStart: (_) => FocusScope.of(context).unfocus(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = _hsv.toColor();
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      constraints: const BoxConstraints(maxWidth: 420),
      backgroundColor: theme.colorScheme.surface,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Màu tùy chỉnh', style: theme.textTheme.titleLarge),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _swatch('Ban đầu', widget.initial),
                      _swatch('Đang chọn', color),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _slider(
              label: 'Sắc độ',
              value: _hsv.hue,
              max: 360,
              unit: '°',
              colors: [
                for (var i = 0; i <= 6; i++)
                  HSVColor.fromAHSV(1, i * 60.0, 1, 1).toColor(),
              ],
              onChanged: (hue) => _adjust(_hsv.withHue(hue)),
            ),
            _slider(
              label: 'Độ bão hòa',
              value: _hsv.saturation * 100,
              max: 100,
              unit: '%',
              colors: [
                _hsv.withSaturation(0).toColor(),
                _hsv.withSaturation(1).toColor(),
              ],
              onChanged: (s) => _adjust(_hsv.withSaturation(s / 100)),
            ),
            _slider(
              label: 'Độ sáng',
              value: _hsv.value * 100,
              max: 100,
              unit: '%',
              colors: [Colors.black, _hsv.withValue(1).toColor()],
              onChanged: (v) => _adjust(_hsv.withValue(v / 100)),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('theme-hex'),
              controller: _hex,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Mã màu HEX',
                hintText: '#EE0033',
                errorText:
                    _invalid ? 'Nhập 6 ký tự 0–9, A–F, ví dụ #EE0033.' : null,
                errorMaxLines: 4,
              ),
              onChanged: _readHex,
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 6,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const ValueKey('pick-color'),
                  onPressed:
                      _invalid ? null : () => Navigator.of(context).pop(color),
                  child: const Text('Chọn màu'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Vẽ phổ màu trong đúng giới hạn mà Slider dùng để định vị nút kéo.
class _SpectrumTrack extends RoundedRectSliderTrackShape {
  const _SpectrumTrack(this.colors, this.outline);

  final List<Color> colors;
  final Color outline;

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
    double additionalActiveTrackHeight = 2,
  }) {
    final rect = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
      isEnabled: isEnabled,
      isDiscrete: isDiscrete,
    );
    final shape = RRect.fromRectAndRadius(
      rect,
      Radius.circular(rect.height / 2),
    );
    final gradient = LinearGradient(
      begin: AlignmentDirectional.centerStart,
      end: AlignmentDirectional.centerEnd,
      colors: colors,
    );
    context.canvas
      ..drawRRect(
        shape,
        Paint()
          ..shader = gradient.createShader(rect, textDirection: textDirection),
      )
      ..drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = outline,
      );
  }
}
