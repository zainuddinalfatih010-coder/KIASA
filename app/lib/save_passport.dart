import 'dart:convert';

import 'package:flutter/services.dart';

Future<bool> savePassport(String pdf) async =>
    await const MethodChannel('id.kiasa/passport')
        .invokeMethod<bool>('save', base64Decode(pdf)) ??
    false;

/// Asks the phone's browser. False when no app can open the address.
Future<bool> openLink(String address) async =>
    await const MethodChannel('id.kiasa/passport')
        .invokeMethod<bool>('open', address) ??
    false;
