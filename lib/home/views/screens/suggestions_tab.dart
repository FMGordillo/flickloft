import 'package:auto_route/annotations.dart';
import 'package:flutter/material.dart';
import 'package:flickloft/home/models/db/home_layout.dart';

@RoutePage()
class SuggestionsTab extends StatelessWidget {
  const SuggestionsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return HomeDataSource.suggestions.build(context, false);
  }
}
