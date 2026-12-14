import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

import '../../../core/services/usage_stats_ledger.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/ui_scale.dart';
import '../../../shared/widgets/glass_surface.dart';
import '../../../shared/widgets/list_controls.dart';

/// "Overall / per device" switch above the General tab's hero.
///
/// Callers show it only when the synced data holds more than one device.
/// [selectedId] is null for Overall.
class ChatStatsDevicePicker extends StatelessWidget {
  final List<DeviceUsage> devices;
  final String? selectedId;
  final ValueChanged<String?> onChanged;

  const ChatStatsDevicePicker({
    super.key,
    required this.devices,
    required this.selectedId,
    required this.onChanged,
  });

  /// Label per device id. Unnamed slots (written by an older version) read as
  /// "Other device"; repeated names get a running number so two phones stay
  /// apart. The number follows the id, which starts with its creation time, so
  /// it does not change hands when one device overtakes another in time spent.
  static Map<String, String> displayNames(List<DeviceUsage> devices) {
    String base(DeviceUsage d) => d.name ?? 'stats_unknown_device'.tr();
    final totals = <String, int>{};
    for (final d in devices) {
      totals[base(d)] = (totals[base(d)] ?? 0) + 1;
    }
    final byId = [...devices]..sort((a, b) => a.id.compareTo(b.id));
    final seen = <String, int>{};
    return {
      for (final d in byId)
        d.id: totals[base(d)] == 1
            ? base(d)
            : '${base(d)} ${seen[base(d)] = (seen[base(d)] ?? 0) + 1}',
    };
  }

  static IconData _icon(DeviceUsage? device) {
    if (device == null) return Icons.public;
    final name = device.name;
    if (name == null) return Icons.devices_other;
    return name.startsWith('Android') || name.startsWith('iOS')
        ? Icons.smartphone
        : Icons.computer;
  }

  void _open(BuildContext context, Map<String, String> names) {
    showGlazePickerSheet(
      context,
      title: 'stats_title'.tr(),
      items: [
        GlazePickerItem(
          label: 'stats_devices_overall'.tr(),
          icon: _icon(null),
          isActive: selectedId == null,
          value: null,
        ),
        for (final device in devices)
          GlazePickerItem(
            label: names[device.id]!,
            hint: device.isThisDevice ? 'stats_this_device'.tr() : null,
            icon: _icon(device),
            isActive: device.id == selectedId,
            value: device.id,
          ),
      ],
      onSelect: (id) {
        if (id != selectedId) onChanged(id as String?);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final names = displayNames(devices);
    final selected = devices.where((d) => d.id == selectedId).firstOrNull;
    return Semantics(
      button: true,
      child: GlassSurface(
        borderRadius: BorderRadius.circular(kGlazeCardRadius),
        onTap: () => _open(context, names),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(_icon(selected), size: 20, color: context.cs.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selected == null
                            ? 'stats_devices_overall'.tr()
                            : names[selected.id]!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: context.cs.onSurface,
                        ),
                      ),
                      if (selected?.isThisDevice ?? false)
                        Text(
                          'stats_this_device'.tr(),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: context.cs.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
