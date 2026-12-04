import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:project6/models/pantry_item.dart';
import 'package:project6/screens/add_pantry_item_screen.dart';
import 'package:project6/services/firestore_service.dart';
import 'package:project6/theme/app_theme.dart';

class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key});
  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  final _service = FirestoreService.instance;
  late final Stream<List<PantryItem>> _stream;

  /// Select mode: tap cards to tick them, then delete them all at once.
  /// Cancel leaves it without changing anything.
  bool _selecting = false;
  final Set<String> _selected = {};

  /// Ids of the items currently on screen (updated by the list's builder).
  Set<String> _latestIds = {};

  @override
  void initState() {
    super.initState();
    _stream = _service.streamPantry();
  }

  void _openAdd() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddPantryItemScreen(onSave: _service.addPantryItem),
      ),
    );
  }

  Future<bool> _confirmDelete(PantryItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete pantry item?'),
        content: Text('Delete "${item.name}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _startSelecting() => setState(() {
        _selecting = true;
        _selected.clear();
      });

  void _stopSelecting() => setState(() {
        _selecting = false;
        _selected.clear();
      });

  void _toggle(String id) => setState(() {
        if (!_selected.remove(id)) _selected.add(id);
      });

  /// Asks first. Cancelling the dialog keeps select mode and the picks.
  Future<void> _deleteSelected(List<String> ids) async {
    if (ids.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ids.length == 1
            ? 'Delete 1 pantry item?'
            : 'Delete ${ids.length} pantry items?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.deletePantryItems(ids);
      if (!mounted) return;
      _stopSelecting();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ids.length == 1
              ? 'Deleted 1 item.'
              : 'Deleted ${ids.length} items.'),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete items: $e')),
        );
      }
    }
  }

  /// Red Delete (N) button shown in select mode. Greyed out with nothing picked.
  Widget _deleteButton(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final picked = _selected.where(_latestIds.contains).toList();
    return FloatingActionButton.extended(
      onPressed: picked.isEmpty ? null : () => _deleteSelected(picked),
      backgroundColor:
          picked.isEmpty ? scheme.surfaceContainerHighest : scheme.error,
      foregroundColor:
          picked.isEmpty ? scheme.onSurfaceVariant : scheme.onError,
      icon: const Icon(Icons.delete_outline),
      label: Text(picked.isEmpty ? 'Delete' : 'Delete (${picked.length})'),
    );
  }

  /// Top row: the swipe hint plus Select, or the select-mode controls.
  Widget _header(BuildContext context, List<PantryItem> items) {
    final textTheme = Theme.of(context).textTheme;
    // Ignore picks for items that have since disappeared.
    final ids = items.map((i) => i.id).toSet();
    final count = _selected.where(ids.contains).length;
    final allSelected = count == items.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 12, 6),
      child: _selecting
          ? Row(
              children: [
                Expanded(
                  child: Text(
                    '$count selected',
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    if (allSelected) {
                      _selected.clear();
                    } else {
                      _selected
                        ..clear()
                        ..addAll(ids);
                    }
                  }),
                  child: Text(allSelected ? 'Deselect all' : 'Select all'),
                ),
                TextButton(
                  onPressed: _stopSelecting,
                  child: const Text('Cancel'),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Text(
                    'Swipe an item left to remove it.',
                    style: textTheme.bodyLarge?.copyWith(
                      color: AppColors.coffeeBean,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _startSelecting,
                  icon: const Icon(Icons.checklist),
                  label: const Text('Select'),
                ),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: StreamBuilder<List<PantryItem>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data!;
          _latestIds = items.map((i) => i.id).toSet();
          if (items.isEmpty) {
            return EmptyState(
              icon: Icons.kitchen,
              title: 'Your pantry is empty',
              message:
                  'Add what you already have at home. It gets subtracted from your shopping list.',
              actionLabel: 'Add pantry item',
              onAction: _openAdd,
            );
          }
          return Column(
            children: [
              _header(context, items),
              Expanded(
                // Two vertical cards per row. The cell height grows with the
                // text size so large fonts don't overflow.
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    mainAxisExtent: 208 *
                        (MediaQuery.textScalerOf(context).scale(14) / 14),
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, i) => _itemRow(context, items[i]),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: _selecting
          ? _deleteButton(context)
          : FloatingActionButton.extended(
              onPressed: _openAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add item'),
            ),
    );
  }

  Widget _itemRow(BuildContext context, PantryItem item) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final status = item.expiryStatus();
    final style = _styleFor(status); // null = no expiry date, theme colors
    final expired = status == ExpiryStatus.expired;
    final subtle = style?.accent ?? scheme.onSurfaceVariant;
    final picked = _selecting && _selected.contains(item.id);
    return Dismissible(
      key: ValueKey(item.id),
      direction: _selecting
          ? DismissDirection.none // no swiping while selecting
          : DismissDirection.endToStart,
      background: Container(
        decoration: BoxDecoration(
          color: scheme.error,
          borderRadius: BorderRadius.zero,
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        child: Icon(Icons.delete, color: scheme.onError, size: 28),
      ),
      confirmDismiss: (_) => _confirmDelete(item),
      onDismissed: (_) => _service.deletePantryItem(item.id),
      // Fills the whole grid cell so every card is the same size.
      child: SizedBox.expand(
        child: AppCard(
          margin: EdgeInsets.zero,
          color: style?.bg,
          borderColor: picked ? scheme.primary : style?.border,
          borderWidth: picked ? 3 : (style == null ? 1 : 1.5),
          onTap: _selecting ? () => _toggle(item.id) : null,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: style == null
                            ? scheme.primaryContainer
                            : Colors.white.withAlpha(expired ? 140 : 255),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.inventory_2_outlined,
                        color: style?.accent ?? scheme.onPrimaryContainer,
                      ),
                    ),
                    const Spacer(),
                    if (_selecting)
                      SizedBox(
                        width: 32,
                        height: 32,
                        child: Checkbox(
                          value: picked,
                          onChanged: (_) => _toggle(item.id),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  capitalize(item.name),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: expired ? subtle : null,
                    decoration: expired ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(Icons.event, size: 16, color: subtle),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _expiryText(item),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          color: subtle,
                          fontWeight: style == null ? null : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (style == null)
                  InfoChip(label: '${formatQty(item.qty)} ${item.unit}')
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(expired ? 140 : 255),
                      borderRadius: BorderRadius.zero,
                    ),
                    child: Text(
                      '${formatQty(item.qty)} ${item.unit}',
                      style: textTheme.bodyMedium?.copyWith(
                        color: style.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Card colors for one expiry status. Kept private to this screen on purpose,
/// so the shared theme file is untouched.
class _ExpiryStyle {
  final Color bg, border, accent;
  const _ExpiryStyle(this.bg, this.border, this.accent);
}

const _freshStyle =
    _ExpiryStyle(Color(0xFF94D194), Color(0xFF2E7D32), Color(0xFF123F18));
const _soonStyle =
    _ExpiryStyle(Color(0xFFFFD54F), Color(0xFFC79100), Color(0xFF4A3500));
const _urgentStyle =
    _ExpiryStyle(Color(0xFFF28B82), Color(0xFFB71C1C), Color(0xFF5C0A06));
const _expiredStyle =
    _ExpiryStyle(Color(0xFFE9E7E4), Color(0xFFC9C5C0), Color(0xFF8A8580));

/// Null means "no expiry date": use the normal theme card.
_ExpiryStyle? _styleFor(ExpiryStatus status) {
  switch (status) {
    case ExpiryStatus.fresh:
      return _freshStyle;
    case ExpiryStatus.soon:
      return _soonStyle;
    case ExpiryStatus.urgent:
      return _urgentStyle;
    case ExpiryStatus.expired:
      return _expiredStyle;
    case ExpiryStatus.none:
      return null;
  }
}

String _expiryText(PantryItem item) {
  final d = item.daysUntilExpiry();
  if (d == null) return 'No expiry date';
  final date = DateFormat('MMM d').format(item.expiryDate!);
  if (d < 0) return 'Expired $date';
  if (d == 0) return 'Expires today';
  if (d == 1) return 'Expires tomorrow';
  return 'Expires in $d days \u00b7 $date';
}
