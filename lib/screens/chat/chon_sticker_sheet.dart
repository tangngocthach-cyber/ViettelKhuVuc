import 'package:flutter/material.dart';

import '../../appearance.dart';
import '../../models/sticker.dart';
import '../../theme.dart';
import '../../widgets/vkv_stickers.dart';

/// Trả về chuỗi gửi qua kênh chat thông thường. Giữ cả bộ cũ và lịch sử cũ.
class ChonStickerSheet extends StatefulWidget {
  const ChonStickerSheet({super.key});

  @override
  State<ChonStickerSheet> createState() => _ChonStickerSheetState();
}

class _ChonStickerSheetState extends State<ChonStickerSheet> {
  static final _groups = VkvStickers.list.map((s) => s.group).toSet().toList();
  bool _classic = false;
  String _group = _groups.first;

  @override
  Widget build(BuildContext context) {
    final accent = Appearance.of(context).primary;
    final modern = VkvStickers.list.where((s) => s.group == _group).toList();
    final classic = danhSachSticker.where((s) => s.chuDe == _group).toList();
    final groups = _classic
        ? {for (final item in ChuDeSticker.tatCa) item.ma: item.ten}
        : {for (final group in _groups) group: group};
    final compact = MediaQuery.sizeOf(context).height < 480;
    return DraggableScrollableSheet(
      initialChildSize: compact ? .94 : .68,
      minChildSize: compact ? .75 : .46,
      maxChildSize: .97,
      expand: false,
      builder: (context, scroll) {
        void select(String group) {
          if (scroll.hasClients) scroll.jumpTo(0);
          setState(() => _group = group);
        }

        return SafeArea(
          top: false,
          child: Column(
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(top: 8, bottom: 2),
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: accent, size: 20),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _classic ? 'Nhãn dán cũ' : 'Chuyện của Mía',
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        _classic = !_classic;
                        select(
                          _classic
                              ? ChuDeSticker.tatCa.first.ma
                              : _groups.first,
                        );
                      },
                      child: Text(_classic ? 'Mía' : 'Bộ cũ'),
                    ),
                    IconButton(
                      tooltip: 'Đóng nhãn dán',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  key: ValueKey(_classic),
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  children: [
                    for (final group in groups.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: ChoiceChip(
                          showCheckmark: false,
                          label: Text(group.value),
                          selected: _group == group.key,
                          selectedColor: accent,
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _group == group.key
                                ? Colors.white
                                : context.mauChuChinh,
                          ),
                          onSelected: (_) => select(group.key),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  controller: scroll,
                  cacheExtent: 0,
                  addAutomaticKeepAlives: false,
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 118,
                    mainAxisExtent: 106,
                    crossAxisSpacing: 5,
                    mainAxisSpacing: 5,
                  ),
                  itemCount: _classic ? classic.length : modern.length,
                  itemBuilder: (context, index) {
                    final sticker = _classic ? null : modern[index];
                    final label = sticker?.label ?? classic[index].chu;
                    final encoded = sticker?.message ?? classic[index].maHoaGui;
                    return Material(
                      color: context.mauNenO,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.pop(context, encoded),
                        child: Semantics(
                          button: true,
                          label: 'Gửi nhãn dán $label',
                          excludeSemantics: true,
                          child: Column(
                            children: [
                              Expanded(
                                child: Center(
                                  child: sticker == null
                                      ? Text(
                                          classic[index].emoji,
                                          style: const TextStyle(fontSize: 38),
                                        )
                                      : VkvSticker(
                                          key: ValueKey(sticker.id),
                                          id: sticker.id,
                                          size: 72,
                                        ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                                child: Text(
                                  label,
                                  maxLines: 2,
                                  textAlign: TextAlign.center,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.16,
                                    color: context.mauChuChinh,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<String?> moChonSticker(BuildContext context) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const ChonStickerSheet(),
    );
