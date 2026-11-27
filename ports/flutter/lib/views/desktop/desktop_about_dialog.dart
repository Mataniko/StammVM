import 'package:fluent_ui/fluent_ui.dart';
import '../widgets/stammvm_wordmark.dart';

class DesktopAboutDialog extends StatelessWidget {
  final VoidCallback onBack;

  const DesktopAboutDialog({
    super.key,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF141312),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Back',
                  child: IconButton(
                    icon: const Icon(FluentIcons.back, size: 16),
                    onPressed: onBack,
                  ),
                ),
                const SizedBox(width: 12),
                const Flexible(child: StammVMWordmark(fontSize: 24)),
              ],
            ),
            const SizedBox(height: 24),
            _buildRow('Application', 'StammVM'),
            _buildRow('Version', '2.10 (Modular Clean Architecture)'),
            _buildRow('Engine Core', 'ISO C++20 ScummVM Core (`stammvm_core`)'),
            _buildRow('Frontend', 'Flutter Layered Facade (Desktop & Mobile)'),
            _buildRow('Menu Shortcuts', 'F5 (Game Menu) · Ctrl+F5 (StammVM Menu)'),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180, minWidth: 96),
              child: Text(
                label,
                style: const TextStyle(fontSize: 12, color: Color(0xFF9A958C)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFFFAF8F4),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
