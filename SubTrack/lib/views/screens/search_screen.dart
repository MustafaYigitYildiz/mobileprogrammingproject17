import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../viewmodels/subscription_list_vm.dart';
import '../widgets/common.dart';
import '../widgets/subscription_tile.dart';
import 'home_screen.dart';

/// Search by name, plan or category (search icon on Home).
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final vm = context.watch<SubscriptionListViewModel>();
    final results = vm.search(_query.text);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
              child: Row(
                children: [
                  HeaderIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => Navigator.of(context).pop()),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: _query,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      style: AppText.bodyLarge(c.text, w: FontWeight.w500),
                      decoration: InputDecoration(
                        hintText: 'Search subscriptions',
                        hintStyle: AppText.bodyLarge(c.text3, w: FontWeight.w400),
                        filled: true,
                        fillColor: c.surface,
                        isDense: true,
                        prefixIcon: Icon(Icons.search_rounded, color: c.text2),
                        suffixIcon: _query.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear',
                                icon: Icon(Icons.close_rounded, color: c.text2),
                                onPressed: () => setState(_query.clear),
                              ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: c.border),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: c.border),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: c.primary, width: 1.5),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _query.text.trim().isEmpty
                  ? Center(child: Text('Type a service, plan or category', style: AppText.body(c.text3)))
                  : results.isEmpty
                  ? Center(child: Text('No matches for "${_query.text.trim()}"', style: AppText.body(c.text3)))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: results.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) =>
                          SubscriptionTile(subscription: results[i], onTap: () => HomeScreen.openDetail(context, results[i])),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
