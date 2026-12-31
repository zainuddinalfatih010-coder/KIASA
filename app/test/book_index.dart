import 'dart:io';

/// The index the local service wrote, else the one shipped with the source.
final bookIndex = [
  File('../.local/integrated/catalog.json'),
  File('../fixtures/catalog.json'),
].firstWhere((file) => file.existsSync());
