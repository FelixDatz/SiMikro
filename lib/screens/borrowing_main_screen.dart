import 'package:flutter/material.dart';

import '../models/item_model.dart';
import '../models/user_model.dart';
import '../services/borrow_service.dart';
import '../services/item_service.dart';
import '../widgets/inventory_catalog_view.dart';
import '../widgets/state_views.dart';
import 'borrowing_form_screen.dart';

/// Halaman Peminjaman / Katalog Barang (real-time Firestore).
class BorrowingMainScreen extends StatefulWidget {
  const BorrowingMainScreen({
    super.key,
    required this.user,
    this.itemService,
    this.borrowService,
  });

  final UserModel user;
  final ItemService? itemService;
  final BorrowService? borrowService;

  @override
  State<BorrowingMainScreen> createState() => _BorrowingMainScreenState();
}

class _BorrowingMainScreenState extends State<BorrowingMainScreen> {
  late final ItemService _itemService = widget.itemService ?? ItemService();
  late Stream<List<InventoryItem>> _itemsStream = _itemService.itemsStream();

  void _retry() {
    setState(() {
      _itemsStream = _itemService.itemsStream();
    });
  }

  Future<void> _openBorrowForm() async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BorrowingFormScreen(
          user: widget.user,
          itemService: widget.itemService,
          borrowService: widget.borrowService,
        ),
      ),
    );
    if (mounted && submitted == true) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Halaman Peminjaman'),
        actions: [
          IconButton(
            onPressed: _openBorrowForm,
            tooltip: 'Ajukan Peminjaman',
            icon: const Icon(Icons.assignment_add),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openBorrowForm,
        icon: const Icon(Icons.add_box_outlined),
        label: const Text('Ajukan Pinjam'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<InventoryItem>>(
          stream: _itemsStream,
          builder: (context, itemSnap) {
            if (itemSnap.hasError) {
              return ErrorStateView(error: itemSnap.error, onRetry: _retry);
            }
            if (itemSnap.connectionState == ConnectionState.waiting) {
              return const LoadingView(message: 'Memuat katalog...');
            }
            final items = itemSnap.data ?? const <InventoryItem>[];
            return InventoryCatalogView(
              items: items,
              user: widget.user,
              showHeader: false,
              itemService: widget.itemService,
              borrowService: widget.borrowService,
              onBorrowingSubmitted: () {
                if (mounted) Navigator.of(context).pop(true);
              },
            );
          },
        ),
      ),
    );
  }
}
