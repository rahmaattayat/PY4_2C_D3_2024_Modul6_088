import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mongo_dart/mongo_dart.dart';

import 'package:logbook_app_088/services/mongo_service.dart';
import 'package:logbook_app_088/features/logbook/models/log_model.dart';
import 'package:logbook_app_088/helpers/log_helper.dart';

void main() {
  const sourceFile = 'privacy_leak_test.dart';

  setUpAll(() async {
    await dotenv.load(fileName: '.env');
  });

  test('RBAC Security Check: Private logs should NOT be visible to teammates', () async {
    final mongo = MongoService();
    await mongo.connect();

    final String teamId = 'test_team';
    final String userA = 'userA';
    final String userB = 'userB';

    // prepare two logs by userA: one private, one public
    final privateLog = LogModel(
      id: ObjectId().oid,
      title: 'Private Entry',
      description: 'This should remain hidden to others',
      category: 'Test',
      date: DateTime.now().toString(),
      author: userA,
      teamId: teamId,
      isPublic: false,
    );

    final publicLog = LogModel(
      id: ObjectId().oid,
      title: 'Public Entry',
      description: 'This can be seen by teammates',
      category: 'Test',
      date: DateTime.now().toString(),
      author: userA,
      teamId: teamId,
      isPublic: true,
    );

    // insert both into the collection
    await mongo.insertLog(privateLog);
    await mongo.insertLog(publicLog);

    // action: userB fetches logs for the same team
    final results = await mongo.getLogs(userB, teamId);

    // assert: only the public log should be returned
    expect(results.length, 1, reason: 'Teammate must only see public entries');
    expect(results.first.isPublic, true);

    // cleanup: remove inserted documents using userA ownership check
    await mongo.deleteLog(ObjectId.fromHexString(privateLog.id!), userA);
    await mongo.deleteLog(ObjectId.fromHexString(publicLog.id!), userA);

    await mongo.close();
  });
}
