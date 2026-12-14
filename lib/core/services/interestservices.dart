// lib/data/services/interest_service.dart

import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../api_Constant/api_Constant.dart';

class InterestService {
  Future<bool> addUserInterests({
    required String userId,
    required List<int> interestIds,
  }) async {
    final url = Uri.parse(ApiConstants.addUserInterests(userId));

    final response = await http.post(
      url,
      headers: {
        "Content-Type": "application/json",
        //"Authorization": "Bearer ${yourToken}", // agar auth required hai
      },
      body: jsonEncode({"interestIds": interestIds}),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = jsonDecode(response.body);
      return data["success"] == true;
    }
    return false;
  }
}
