// AI search: plain-language questions over the community's members, issues and tasks.
// Runs on Gemini through Firebase AI Logic on this app's own Firebase project: no server, no API key in the app.
import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:intl/intl.dart';

import '../config.dart';
import '../data/api.dart' show AppError;
import '../logic/ai_catalog.dart';
import '../logic/dates.dart';
import '../models.dart';

const aiSearchModel = 'gemini-3.5-flash-lite';

GenerativeModel? _model;

GenerativeModel _getModel() {
  final keys = Schema.array(items: Schema.string());
  return _model ??= FirebaseAI.googleAI().generativeModel(
    model: aiSearchModel,
    generationConfig: GenerationConfig(
      temperature: 0.1,
      responseMimeType: 'application/json',
      responseSchema: Schema.object(properties: {
        'answer': Schema.string(description: 'A short, friendly answer to the search.'),
        'issueKeys': keys,
        'taskKeys': keys,
        'memberKeys': keys,
      }),
    ),
  );
}

Future<SearchResult> aiSearch(String question, {
  required List<Member> members,
  required List<Issue> issues,
  required List<TaskItem> tasks,
  required Member me,
}) async {
  final catalog = buildCatalog(members: members, issues: issues, tasks: tasks, meId: me.id);
  final now = DateTime.now();
  final prompt = [
    searchInstructions(
      communityName: communityName,
      today: '${DateFormat('EEEE').format(now)}, ${todayISO(now)}',
      meName: me.name,
      meKey: catalog.meKey,
    ),
    '',
    'COMMUNITY DATA',
    catalog.text,
    '',
    'SEARCH: ${question.trim()}',
  ].join('\n');

  try {
    final response = await _getModel().generateContent([Content.text(prompt)]).timeout(const Duration(seconds: 45));
    return resolveResults(response.text, catalog);
  } catch (error) {
    final text = error.toString();
    // Shows in `adb logcat` / the Xcode console, so a failure can be diagnosed.
    debugPrint('AI search failed: $text');
    if (RegExp(r'api-not-enabled|SERVICE_DISABLED|has not been used|is disabled', caseSensitive: false).hasMatch(text)) {
      throw AppError("AI search isn't switched on for this app yet. An organizer needs to enable Firebase AI Logic in the Firebase console.");
    }
    if (RegExp(r'App Check', caseSensitive: false).hasMatch(text)) {
      throw AppError('AI search is blocked by Firebase App Check. An organizer needs to turn off App Check enforcement for AI Logic in the Firebase console.');
    }
    if (RegExp(r'quota|429|RESOURCE_EXHAUSTED', caseSensitive: false).hasMatch(text)) {
      throw AppError('AI search has hit its usage limit for the moment. Wait a minute, then try again.');
    }
    throw AppError("AI search didn't get an answer from Gemini. Check your internet connection and try again. If it keeps happening, tell an organizer.");
  }
}
