import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants.dart';
import '../models/job_model.dart';

/// Service for generating cover letters through the Supabase Edge Function.
class OpenAIService {
  Future<String> generateCoverLetter(Job job, {String? resumeText}) async {
    try {
      // Send the signed-in user's access token when present, so the edge
      // function can apply the user limit. Guests send the anon key.
      final session = Supabase.instance.client.auth.currentSession;
      final token = session?.accessToken ?? AppConstants.supabaseAnonKey;

      // Call Supabase Edge Function instead of OpenAI directly
      final response = await http.post(
        Uri.parse(
            '${AppConstants.supabaseUrl}/functions/v1/generate-cover-letter'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
          'apikey': AppConstants.supabaseAnonKey,
        },
        body: jsonEncode({
          'jobTitle': job.title,
          'company': job.company,
          'description': job.description,
          'resumeUrl': job.resumeUrl,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['coverLetter'].toString().trim();
      } else {
        final error = jsonDecode(response.body);
        throw Exception(
            'Failed to generate cover letter: ${error['error'] ?? response.body}');
      }
    } catch (e) {
      throw Exception('Error generating cover letter: $e');
    }
  }
}
