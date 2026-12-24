import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cypress_realworld_for_personal_portfolio_mobile/core/api_client.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';

import 'fake_api.dart';

const testUser = {
  'id': 'u1',
  'firstName': 'Ada',
  'lastName': 'Kim',
  'username': 'tester',
};

Map<String, dynamic> testAccount(
  String id, {
  String bank = 'Test Bank One',
  String number = '123456789',
  bool isDeleted = false,
  int? balance,
}) =>
    {
      'id': id,
      'bankName': bank,
      'accountNumber': number,
      'isDeleted': isDeleted,
      if (balance != null) 'balance': balance,
    };

/// A transaction as the server sends it. [amount] is in cents.
Map<String, dynamic> testTransaction(
  String id, {
  String sender = 'Alice Test',
  String receiver = 'Bob Test',
  String description = 'Test payment',
  int amount = 500,
  String status = 'complete',
  int likes = 0,
  int comments = 0,
  String? senderId,
  String? receiverId,
  List<String>? likedBy,
  List<String>? commentTexts,
  String createdAt = '2026-11-10T03:04:05.000Z',
}) =>
    {
      'id': id,
      'createdAt': createdAt,
      'senderId': senderId ?? 's-$id',
      'receiverId': receiverId ?? 'r-$id',
      'senderName': sender,
      'receiverName': receiver,
      'description': description,
      'amount': amount,
      'status': status,
      'likes': likedBy != null
          ? [for (var i = 0; i < likedBy.length; i++) {'id': 'l$i', 'userId': likedBy[i]}]
          : List<Map<String, dynamic>>.generate(likes, (i) => {'id': 'l$i', 'userId': 'other$i'}),
      'comments': commentTexts != null
          ? [
              for (var i = 0; i < commentTexts.length; i++)
                {
                  'id': 'c$i',
                  'content': commentTexts[i],
                  'userId': 'u2',
                  'createdAt': '2026-11-09T18:51:10.224Z',
                }
            ]
          : List<Map<String, dynamic>>.generate(
              comments, (i) => {'id': 'c$i', 'content': 'Comment $i', 'userId': 'u2'}),
    };

/// A notification as the server sends it. [kind] is `received`, `like` or
/// `comment`.
Map<String, dynamic> testNotification(
  String id,
  String kind, {
  String name = 'Bob Test',
  String transactionId = 't1',
}) =>
    {
      'id': id,
      'userId': 'u1',
      'transactionId': transactionId,
      'isRead': false,
      'userFullName': name,
      if (kind == 'like') 'likeId': 'like-$id',
      if (kind == 'comment') 'commentId': 'comment-$id',
      if (kind == 'received') 'status': kind,
    };

/// Another user, as the server sends it in the user list.
Map<String, dynamic> testOtherUser(String id, String first, String last, {String? username}) => {
      'id': id,
      'firstName': first,
      'lastName': last,
      'username': username ?? first.toLowerCase(),
    };

/// A bank transfer as the server sends it. Amounts are in cents. The real
/// server sets [transactionId] for a deposit (its line in the home list).
Map<String, dynamic> testTransfer(
  String id,
  String type,
  int amount, {
  String source = 'b1',
  String? transactionId,
  int balanceBefore = 0,
  int balanceAfter = 0,
  String createdAt = '2026-11-09T18:21:22.378Z',
}) =>
    {
      'id': id,
      'userId': 'u1',
      'source': source,
      'amount': amount,
      'type': type,
      'status': 'completed',
      'transactionId': transactionId,
      'balanceBefore': balanceBefore,
      'balanceAfter': balanceAfter,
      'createdAt': createdAt,
    };

/// A small in-memory copy of the web API. No network is used.
/// Set the flags to make a request fail.
class FakeServer {
  FakeServer({
    this.signedIn = false,
    List<Map<String, dynamic>> accounts = const [],
  }) : accounts = [...accounts];

  bool signedIn;
  bool loginOk = true;
  bool down = false;
  bool failSignUp = false;

  /// A 500 with JSON at sign-up, as the newer server sends it.
  bool signUpServerError = false;
  bool failAccountList = false;
  bool failAccountCreate = false;
  bool failAccountDelete = false;

  /// Status and text for `DELETE /bankAccounts/:id` (null = the real rules).
  int? accountDeleteStatus;
  String accountDeleteMessage = 'refused';

  /// All accounts the server holds. Like the real server, a deleted account
  /// stays here with `isDeleted: true` and is still returned by the list call.
  final List<Map<String, dynamic>> accounts;

  /// The accounts that are not deleted.
  List<Map<String, dynamic>> get activeAccounts =>
      accounts.where((a) => a['isDeleted'] != true).toList();

  /// The three transaction lists (web tabs: Everyone, Friends, Mine).
  final List<Map<String, dynamic>> everyone = [];
  final List<Map<String, dynamic>> mine = [];

  /// The signed-in user's balance in cents. Payments and accepted requests change it.
  int balance = 0;

  /// What the user saved in 설정 (email, phone, name, privacy...). Shown on top of testUser.
  final Map<String, dynamic> profile = {};

  /// Status code for  (null = it works and answers 204).
  int? updateUserStatus;

  /// The field a 422 of that request names.
  String? updateUserFieldError;

  Map<String, dynamic> get user => {...testUser, ...profile, 'balance': balance};

  /// Other users for the "새 거래" list. `GET /users/search?q=` filters them.
  final List<Map<String, dynamic>> users = [];
  final List<String> userQueries = [];

  bool failUsers = false;

  /// The signed-in user's deposits and withdrawals.
  final List<Map<String, dynamic>> transfers = [];
  bool failTransfers = false;

  /// Status code for `POST /bankTransfers` (null = the real rules below).
  int? moveMoneyStatus;

  /// The signed-in user's loans, newest first, and their repayments by loan id.
  final List<Map<String, dynamic>> loans = [];
  final Map<String, List<Map<String, dynamic>>> repayments = {};

  /// The signed-in user's automatic transfers, newest first, and their runs by id.
  final List<Map<String, dynamic>> autoTransfers = [];
  final Map<String, List<Map<String, dynamic>>> autoTransferRuns = {};

  /// A refusal (400) of `POST /loans/:id/repayments` and `POST /autoTransfers`.
  String? loanRefusal;
  String? autoTransferRefusal;

  ResponseBody? _loansAndAutoTransfers(RequestOptions o, String key) {
    final parts = o.path.split('/');
    if (key == 'GET /loans/options') {
      return jsonBody(200, {
        'products': [
          {'id': 'mortgage', 'name': '주택담보대출', 'maxDollars': 500000, 'annualRateBp': 380},
          {'id': 'credit', 'name': '신용대출', 'maxDollars': 50000, 'annualRateBp': 590},
        ],
        'banks': [
          {'name': 'KP국민은행'},
          {'name': '신환은행'},
        ],
      });
    }
    if (key == 'GET /loans') return jsonBody(200, {'loans': [...loans]});
    if (key == 'POST /loans') {
      final body = o.data as Map<String, dynamic>;
      final loan = testLoan(
        'loan${_nextId++}',
        product: body['product'] as String,
        bank: body['bankName'] as String,
        dollars: body['amount'] as int,
        remaining: (body['amount'] as int) * 100,
      );
      loans.insert(0, loan);
      return jsonBody(201, {'loan': loan});
    }
    if (parts.length == 4 && parts[1] == 'loans') {
      if (o.method == 'GET') return jsonBody(200, {'repayments': repayments[parts[2]] ?? const <Object>[]});
      if (loanRefusal != null) return jsonBody(400, {'error': loanRefusal});
      final loan = loans.firstWhere((l) => l['id'] == parts[2]);
      loan['remaining'] = (loan['remaining'] as int) - ((o.data as Map<String, dynamic>)['amount'] as int) * 100;
      return jsonBody(201, {'loan': loan});
    }
    if (key == 'GET /autoTransfers') return jsonBody(200, {'autoTransfers': [...autoTransfers]});
    if (key == 'POST /autoTransfers') {
      if (autoTransferRefusal != null) return jsonBody(400, {'error': autoTransferRefusal});
      final body = o.data as Map<String, dynamic>;
      autoTransfers.insert(
        0,
        testAutoTransfer('auto${_nextId++}', kind: body['kind'] as String, day: body['dayOfMonth'] as int),
      );
      return jsonBody(201, {'autoTransfer': autoTransfers.first});
    }
    if (parts.length == 4 && parts[1] == 'autoTransfers') {
      return jsonBody(200, {'runs': autoTransferRuns[parts[2]] ?? const <Object>[]});
    }
    if (o.method == 'DELETE' && parts.length == 3 && parts[1] == 'autoTransfers') {
      final auto = autoTransfers.firstWhere((a) => a['id'] == parts[2]);
      auto
        ..['status'] = 'canceled'
        ..['nextRunOn'] = null;
      return ResponseBody.fromString('', 204);
    }
    return null;
  }

  /// The open `GET /notifications/stream` connections (Server-Sent Events).
  final List<StreamController<List<int>>> streams = [];

  /// A status for `GET /notifications/stream` (null = it opens and stays open).
  int? streamStatus;

  /// Sends a notification to every open stream, as the server does.
  void push(Map<String, dynamic> notification) => _write('event: notification\ndata: ${jsonEncode(notification)}\n\n');

  /// The server's 25-second ping.
  void ping() => _write(': ping\n\n');

  void _write(String text) {
    for (final stream in streams) {
      stream.add(utf8.encode(text));
    }
  }

  /// The server (or the network) closes every open stream.
  void closeStreams() {
    for (final stream in [...streams]) {
      stream.close();
    }
    streams.clear();
  }

  /// Every notification. Marking one as read sets its `isRead`.
  final List<Map<String, dynamic>> notifications = [];
  bool failNotifications = false;

  /// A server that does not know `?include=read`: only unread ones come.
  bool oldNotificationServer = false;
  bool failMarkRead = false;
  bool failLike = false;
  bool failComment = false;

  Map<String, dynamic>? _transaction(String id) {
    final all = [...everyone, ...mine];
    final found = all.where((t) => t['id'] == id);
    return found.isEmpty ? null : found.first;
  }

  /// The password of the signed-in user (what `POST /users/verifyPassword` accepts).
  String password = 'pw-1234';

  /// The bank accounts of other users, by user id. A user that is not here has one
  /// account (the server shows only the id, the bank and the last 4 digits).
  final Map<String, List<Map<String, dynamic>>> otherAccounts = {};

  List<Map<String, dynamic>> _otherAccountsOf(String userId) =>
      otherAccounts[userId] ??
      [
        {'id': 'o-$userId', 'bankName': 'Other Bank', 'accountNumberLast4': '5555'},
      ];

  /// Status code for `POST /transactions` (null = success).
  int? createTransactionStatus;

  /// The `error` text of that refusal.
  String createTransactionMessage = 'refused';

  /// Page numbers (1, 2, ...) for which a list request fails.
  final Set<int> failPages = {};
  bool failTransactionDetail = false;

  /// Every list request, as `/path:page`.
  final List<String> feedRequests = [];

  /// The query of every list request (page, limit, and the filters if any).
  final List<Map<String, dynamic>> feedQueries = [];

  /// What the server returns when a request has a date or amount filter.
  final List<Map<String, dynamic>> filtered = [];

  Map<String, List<Map<String, dynamic>>> get _feeds => {
        '/transactions/public': everyone,
        '/transactions': mine,
      };

  /// Every request, as `METHOD /path`.
  final List<String> calls = [];

  /// The last body sent to each `METHOD /path`.
  final Map<String, Object?> bodies = {};

  int _nextId = 1;

  ApiClient client() => ApiClient(
        baseUrl: 'http://api.test/api',
        cookieJar: CookieJar(),
        adapter: FakeAdapter(handle),
      );

  /// Requests (`METHOD /path`) that the server does, but whose answer never comes.
  final Set<String> loseAnswer = {};

  /// Requests that get a 500 HTML page instead of JSON.
  final Set<String> htmlError = {};

  /// Requests that get a 200 the app cannot read.
  final Set<String> strangeAnswer = {};

  /// Requests the proxy refuses (429, an HTML page).
  final Set<String> rateLimited = {};

  /// User names that are used (409 at sign-up).
  final Set<String> takenUsernames = {};

  /// The server is being started again: the proxy answers everything with a 502 page.
  bool restarting = false;

  /// The server forgot the session (a restart, for example): every protected
  /// request answers 401.
  bool sessionLost = false;

  /// When set, [gate] can hold an answer back until a test lets it go.
  Future<void>? Function(String key)? gate;

  FutureOr<ResponseBody> handle(RequestOptions o) {
    final key = '${o.method} ${o.path}';
    final answer = _answer(o, key);
    if (loseAnswer.contains(key)) {
      throw DioException.receiveTimeout(timeout: const Duration(seconds: 15), requestOptions: o);
    }
    final wait = gate?.call(key);
    return wait == null ? answer : wait.then((_) => answer);
  }

  ResponseBody _answer(RequestOptions o, String key) {
    calls.add(key);
    bodies[key] = o.data;
    if (down) {
      throw DioException.connectionError(requestOptions: o, reason: 'down');
    }
    if (htmlError.contains(key)) {
      return ResponseBody.fromString('<html>Error: secret stack</html>', 500, headers: {
        Headers.contentTypeHeader: ['text/html'],
      });
    }
    if (restarting) {
      return ResponseBody.fromString('<html><h1>502 Bad Gateway</h1></html>', 502, headers: {
        Headers.contentTypeHeader: ['text/html'],
      });
    }
    if (rateLimited.contains(key)) {
      return ResponseBody.fromString('<html><h1>429 Too Many Requests</h1></html>', 429, headers: {
        Headers.contentTypeHeader: ['text/html'],
      });
    }
    if (strangeAnswer.contains(key)) return jsonBody(200, {'nothing': 'here', 'results': 'text', 'account': 1, 'transaction': 1});
    if (sessionLost && !const {'POST /login', 'POST /users'}.contains(key)) {
      return jsonBody(401, {'error': 'Unauthorized'});
    }

    switch (key) {
      case 'GET /checkAuth':
        return signedIn
            ? jsonBody(200, {'user': user})
            : jsonBody(401, {'error': 'User is unauthorized'});
      case 'POST /login':
        if (!loginOk) return jsonBody(401, 'Unauthorized');
        signedIn = true;
        sessionLost = false;
        return jsonBody(200, {'user': user});
      case 'POST /users':
        if (signUpServerError) return jsonBody(500, {'error': 'internal server error'});
        if (failSignUp) return jsonBody(400, {'error': 'bad'});
        // Like the real server: a phone number is required at sign-up.
        final phone = (o.data as Map<String, dynamic>)['phoneNumber'];
        if (phone is! String || !RegExp(r'^(?:\+?\d[\d\s()-]{5,18}|\(\d[\d\s()-]{4,17})\d$').hasMatch(phone.trim())) {
          return jsonBody(422, {
            'errors': [
              {'msg': 'phoneNumber is required and must be a valid phone number', 'param': 'phoneNumber', 'location': 'body'},
            ],
          });
        }
        if (takenUsernames.contains((o.data as Map<String, dynamic>)['username'])) {
          return jsonBody(409, {'error': 'this username is already taken'});
        }
        return jsonBody(201, {'user': testUser});
      case 'GET /users':
        userQueries.add('');
        return failUsers
            ? jsonBody(500, {'error': 'boom'})
            : jsonBody(200, {'results': users});
      case 'GET /users/search':
        final q = '${o.queryParameters['q'] ?? ''}'.toLowerCase();
        userQueries.add(q);
        if (failUsers) return jsonBody(500, {'error': 'boom'});
        final found = users.where((u) =>
            '${u['firstName']} ${u['lastName']} ${u['username']}'.toLowerCase().contains(q));
        return jsonBody(200, {'results': found.toList()});
      case 'POST /transactions':
        if (createTransactionStatus != null) {
          return jsonBody(createTransactionStatus!, {'error': createTransactionMessage});
        }
        final body = o.data as Map<String, dynamic>;
        final receiver = users.firstWhere((u) => u['id'] == body['receiverId']);
        // The real server knows only `payment`.
        if (body['transactionType'] != 'payment') {
          return jsonBody(422, {
            'errors': [
              {'msg': 'Invalid value', 'param': 'transactionType', 'location': 'body'},
            ],
          });
        }
        // The real rules: both accounts and the password are needed, and my account
        // must hold enough.
        final myId = body['myAccountId'];
        if (myId is! String) {
          return jsonBody(422, {
            'errors': [
              {'msg': 'Invalid value', 'param': 'myAccountId', 'location': 'body'},
            ],
          });
        }
        final mineFound = accounts.where((a) => a['id'] == myId && a['isDeleted'] != true);
        if (mineFound.isEmpty) return jsonBody(404, {'error': 'bank account not found'});
        final myAccount = mineFound.first;
        final cents = (body['amount'] as int) * 100;
        if (body['password'] != password) return jsonBody(403, {'error': 'the password is not correct'});
        if (body['otherAccountId'] is! String) {
          return jsonBody(422, {
            'errors': [
              {'msg': 'Invalid value', 'param': 'otherAccountId', 'location': 'body'},
            ],
          });
        }
        if ((myAccount['balance'] as int? ?? 0) < cents) {
          return jsonBody(400, {'error': 'not enough balance in this bank account'});
        }
        myAccount['balance'] = (myAccount['balance'] as int? ?? 0) - cents;
        final created = testTransaction(
          'new${_nextId++}',
          sender: 'Ada Kim',
          receiver: '${receiver['firstName']} ${receiver['lastName']}',
          description: body['description'] as String,
          amount: (body['amount'] as int) * 100,
          senderId: 'u1',
          receiverId: receiver['id'] as String,
        );
        created['myAccount'] = {
          'bankName': myAccount['bankName'],
          'balanceAfter': myAccount['balance'],
        };
        mine.insert(0, created);
        balance -= created['amount'] as int;
        return jsonBody(200, {'transaction': created});
      case 'POST /users/verifyPassword':
        return (o.data as Map<String, dynamic>)['password'] == password
            ? ResponseBody.fromString('', 204)
            : jsonBody(403, {'error': 'the password is not correct'});
      case 'POST /logout':
        signedIn = false;
        return ResponseBody.fromString('', 302);
      case 'GET /bankAccounts':
        return failAccountList
            ? jsonBody(500, {'error': 'boom'})
            : jsonBody(200, {'results': accounts});
      case 'POST /bankAccounts':
        if (failAccountCreate) return jsonBody(400, {'error': 'bad'});
        final body = o.data as Map<String, dynamic>;
        final account = {'id': 'new${_nextId++}', ...body, 'isDeleted': false, 'balance': 0};
        accounts.add(account);
        return jsonBody(200, {'account': account});
    }
    if (o.method == 'GET' && o.path.startsWith('/bankAccounts/of-user/')) {
      final userId = o.path.substring('/bankAccounts/of-user/'.length);
      return jsonBody(200, {'results': _otherAccountsOf(userId)});
    }
    final feed = _feeds[o.path];
    if (o.method == 'GET' && feed != null) {
      final page = int.parse('${o.queryParameters['page'] ?? 1}');
      final limit = int.parse('${o.queryParameters['limit'] ?? 10}');
      feedRequests.add('${o.path}:$page');
      feedQueries.add({...o.queryParameters});
      final hasFilter = o.queryParameters.keys
          .any((k) => k.startsWith('dateRange') || k.startsWith('deposit') || k.startsWith('withdrawal'));
      final source = hasFilter ? filtered : feed;
      if (failPages.contains(page)) return jsonBody(500, {'error': 'boom'});
      final start = (page - 1) * limit;
      final end = start + limit;
      final results = source.skip(start).take(limit).toList();
      return jsonBody(200, {
        'pageData': {
          'page': page,
          'limit': limit,
          'hasNextPages': end < source.length,
          'totalPages': (source.length / limit).ceil(),
        },
        'results': results,
      });
    }
    if (o.method == 'GET' && o.path.startsWith('/transactions/')) {
      if (failTransactionDetail) return jsonBody(500, {'error': 'boom'});
      final id = o.path.substring('/transactions/'.length);
      final all = [...everyone, ...mine];
      final found = all.where((t) => t['id'] == id);
      return found.isEmpty
          ? jsonBody(404, {'error': 'transaction not found'})
          : jsonBody(200, {'transaction': found.first});
    }
    if (o.method == 'PATCH' && o.path.startsWith('/users/')) {
      if (updateUserStatus != null) return jsonBody(updateUserStatus!, {'error': 'refused'});
      if (updateUserFieldError != null) {
        return jsonBody(422, {
          'errors': [
            {'msg': 'Invalid value', 'param': updateUserFieldError, 'location': 'body'},
          ],
        });
      }
      // The real rules: a name cannot be emptied, and only two privacy values.
      final patch = o.data as Map<String, dynamic>;
      for (final name in const ['firstName', 'lastName']) {
        if (patch.containsKey(name) && '${patch[name]}'.trim().isEmpty) {
          return jsonBody(422, {
            'errors': [
              {'msg': '$name is required', 'param': name, 'location': 'body'},
            ],
          });
        }
      }
      if (!const ['public', 'private'].contains(patch['defaultPrivacyLevel'])) {
        return jsonBody(422, {
          'errors': [
            {'msg': 'Invalid value', 'param': 'defaultPrivacyLevel', 'location': 'body'},
          ],
        });
      }
      profile.addAll((o.data as Map<String, dynamic>));
      return ResponseBody.fromString('', 204);
    }
    final loanAnswer = _loansAndAutoTransfers(o, key);
    if (loanAnswer != null) return loanAnswer;
    if (o.method == 'GET' && o.path == '/bankTransfers') {
      return failTransfers
          ? jsonBody(500, {'error': 'boom'})
          : jsonBody(200, {'transfers': [...transfers]});
    }
    if (o.method == 'POST' && o.path == '/bankTransfers') {
      if (moveMoneyStatus != null) return jsonBody(moveMoneyStatus!, {'error': 'refused'});
      final body = o.data as Map<String, dynamic>;
      final amount = body['amount'];
      // The real rules (see the web repo's banktransfer-service).
      if (amount is! int || amount < 1) {
        return jsonBody(422, {
          'errors': [
            {'msg': 'Invalid value', 'param': 'amount', 'location': 'body'},
          ],
        });
      }
      final type = body['type'];
      if (type != 'deposit' && type != 'withdrawal') {
        return jsonBody(400, {'error': 'type must be deposit or withdrawal'});
      }
      final account = accounts.where((a) => a['id'] == body['bankAccountId']);
      if (account.isEmpty) return jsonBody(404, {'error': 'bank account not found'});
      if (account.first['isDeleted'] == true) {
        return jsonBody(400, {'error': 'this bank account was deleted'});
      }
      final cents = amount * 100;
      // Like the newer server: a deposit goes into the bank account (its own
      // balance); a withdrawal comes out of the balance of the user.
      final held = account.first['balance'] as int? ?? 0;
      final before = type == 'deposit' ? held : balance;
      final after = type == 'deposit' ? before + cents : before - cents;
      if (type == 'withdrawal' && after < 0) {
        return jsonBody(400, {'error': 'not enough balance'});
      }
      if (after > 2147483647) {
        return jsonBody(400, {'error': 'the balance would be too large'});
      }
      final transfer = testTransfer(
        'tr${_nextId++}',
        type as String,
        cents,
        source: body['bankAccountId'] as String,
        balanceBefore: before,
        balanceAfter: after,
        createdAt: DateTime.now().toUtc().toIso8601String(),
      );
      if (type == 'deposit') {
        account.first['balance'] = after;
        // Like the newer server: a deposit also makes an "외부 입금" transaction. It is
        // in everyone's list (only the user's own deposits) and in the user's own,
        // never in the friends' list.
        final deposit = testTransaction(
          'dep${_nextId++}',
          sender: '외부 입금',
          receiver: 'Kim Ada',
          description: '외부 입금',
          amount: cents,
          senderId: 'external-deposit',
          receiverId: 'u1',
        )..['source'] = body['bankAccountId'];
        everyone.insert(0, deposit);
        mine.insert(0, deposit);
      } else {
        balance = after;
      }
      transfers.add(transfer);
      return jsonBody(201, {'transfer': transfer});
    }
    if (o.method == 'GET' && o.path == '/notifications/stream') {
      if (!signedIn) return jsonBody(401, {'error': 'User is unauthorized'});
      if (streamStatus != null) return jsonBody(streamStatus!, {'error': 'no stream'});
      final controller = StreamController<List<int>>();
      streams.add(controller);
      controller.add(utf8.encode('retry: 5000\n\n'));
      return ResponseBody(
        controller.stream.map(Uint8List.fromList),
        200,
        headers: {
          Headers.contentTypeHeader: ['text/event-stream'],
        },
      );
    }
    if (o.method == 'GET' && o.path == '/notifications') {
      return failNotifications
          ? jsonBody(500, {'error': 'boom'})
          : jsonBody(200, {
              'results': [
                for (final n in notifications)
                  if (n['isRead'] != true || (o.queryParameters['include'] == 'read' && !oldNotificationServer)) n,
              ],
            });
    }
    if (o.method == 'PATCH' && o.path.startsWith('/notifications/')) {
      if (failMarkRead) return jsonBody(500, {'error': 'boom'});
      final id = o.path.substring('/notifications/'.length);
      for (final n in notifications.where((n) => n['id'] == id)) {
        n['isRead'] = true;
      }
      return ResponseBody.fromString('', 204);
    }
    if (o.method == 'POST' && o.path.startsWith('/likes/')) {
      if (failLike) return jsonBody(500, {'error': 'boom'});
      final t = _transaction(o.path.substring('/likes/'.length));
      if (t == null) return jsonBody(404, {'error': 'not found'});
      // The real rule: one like per user and transaction.
      if ((t['likes'] as List).any((l) => (l as Map)['userId'] == 'u1')) {
        return jsonBody(409, {'error': 'you already like this transaction'});
      }
      (t['likes'] as List).add({'id': 'new${_nextId++}', 'userId': 'u1'});
      return ResponseBody.fromString('OK', 200);
    }
    if (o.method == 'POST' && o.path.startsWith('/comments/')) {
      if (failComment) return jsonBody(500, {'error': 'boom'});
      final t = _transaction(o.path.substring('/comments/'.length));
      if (t == null) return jsonBody(404, {'error': 'not found'});
      final text = (o.data as Map<String, dynamic>)['content'];
      if (text is! String || text.trim().isEmpty) {
        return jsonBody(422, {
          'errors': [
            {'msg': 'content is required', 'param': 'content', 'location': 'body'},
          ],
        });
      }
      (t['comments'] as List).add({
        'id': 'new${_nextId++}',
        'content': (o.data as Map<String, dynamic>)['content'],
        'userId': 'u1',
        'createdAt': DateTime.now().toUtc().toIso8601String(),
      });
      return ResponseBody.fromString('OK', 200);
    }
    if (o.method == 'DELETE' && o.path.startsWith('/bankAccounts/')) {
      if (failAccountDelete) return jsonBody(500, {'error': 'boom'});
      if (accountDeleteStatus != null) return jsonBody(accountDeleteStatus!, {'error': accountDeleteMessage});
      final id = o.path.substring('/bankAccounts/'.length);
      if (accounts.any((a) => a['id'] == id && (a['balance'] as int? ?? 0) != 0)) {
        return jsonBody(400, {'error': 'an account with a balance cannot be deleted'});
      }
      for (final a in accounts.where((a) => a['id'] == id)) {
        a['isDeleted'] = true; // soft delete, as on the real server
      }
      return jsonBody(200, {'account': {'id': id}});
    }
    return jsonBody(404, {'error': 'not found: $key'});
  }
}

/// A loan account of $[dollars] at 5.9% for 12 months. [remaining] is in cents.
Map<String, dynamic> testLoan(
  String id, {
  String product = 'credit',
  String bank = '신환은행',
  int dollars = 1000,
  int interest = 5900,
  required int remaining,
}) =>
    {
      'id': id,
      'product': product,
      'bankName': bank,
      'accountNumber': '123456789012',
      'amount': dollars * 100,
      'termMonths': 12,
      'annualRateBp': 590,
      'interest': interest,
      'remaining': remaining,
      'createdAt': '2026-12-24T03:00:00.000Z',
    };

Map<String, dynamic> testAutoTransfer(
  String id, {
  String kind = 'transfer',
  int day = 31,
  String status = 'active',
}) =>
    {
      'id': id,
      'kind': kind,
      'amount': 10000,
      'dayOfMonth': day,
      'memo': '월세',
      'status': status,
      'nextRunOn': status == 'active' ? '2027-01-31' : null,
      'targetName': 'Park Bob · Other Bank ····5555',
    };
