// Explicit developer probe: never log identity tokens, emails or profile data.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fitvisions/services/ai_generation_service.dart';
import 'package:fitvisions/services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const MaterialApp(home: Scaffold(body: Center(child: Text('FitVisions connection verification')))));
  try {
    final client=HttpClient();
    final response=await (await client.getUrl(Uri.parse('${AiGenerationService.endpoint}/health'))).close();
    final health=jsonDecode(await response.transform(utf8.decoder).join());
    client.close();
    debugPrint('CLOUD_PROBE_HEALTH_${response.statusCode}_AI_${health['ai']}');
    final user=FirebaseAuth.instance.currentUser;
    if(user==null){debugPrint('CLOUD_PROBE_SIGN_IN_REQUIRED');return;}
    final profile=await FirebaseFirestore.instance.collection('users').doc(user.uid).get(const GetOptions(source: Source.server));
    debugPrint('CLOUD_PROBE_FIREBASE_PROFILE_${profile.exists}');
    await NotificationService.enable();
    debugPrint('CLOUD_PROBE_DEVICE_REGISTRATION_${NotificationService.status.value==null}');
    final result=await AiGenerationService.assistance('/chat',{'language':'en','messages':[{'role':'user','content':'How can I create my avatar?'}]});
    debugPrint('CLOUD_PROBE_AI_REPLY_${result.isNotEmpty}');
  } catch(error) {
    // Avoid provider bodies or account data; use only error type.
    debugPrint('CLOUD_PROBE_FAILED_${error.runtimeType}');
  }
}
