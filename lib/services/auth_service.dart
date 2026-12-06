import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/gamification_model.dart';
import '../models/user_model.dart';

class AuthService {
  AuthService(this._auth, this._firestore, this._storage);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;

  Stream<User?> authStateChanges() => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(email: email, password: password);
    final uid = credential.user!.uid;
    final userDoc = await _firestore.collection('users').doc(uid).get();
    if (userDoc.exists && userDoc.data()?['isActive'] == false) {
      await _auth.signOut();
      throw FirebaseAuthException(
        code: 'user-disabled',
        message: 'This account has been deactivated. Please contact support.',
      );
    }
    await _firestore.collection('users').doc(uid).set({
      'lastLoginAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return credential;
  }

  Future<UserCredential> signInWithGoogle() async {
    final googleProvider = GoogleAuthProvider();
    final credential = await _auth.signInWithProvider(googleProvider);
    final firebaseUser = credential.user;
    if (firebaseUser != null) {
      final userRef = _firestore.collection('users').doc(firebaseUser.uid);
      final userDoc = await userRef.get();
      if (!userDoc.exists) {
        final name = (firebaseUser.displayName ?? '').trim().isNotEmpty
            ? firebaseUser.displayName!.trim()
            : 'KRICO Athlete';
        final email = firebaseUser.email ?? '';
        final user = UserModel(
          uid: firebaseUser.uid,
          email: email,
          name: name,
          phone: firebaseUser.phoneNumber ?? '',
          role: UserRole.player,
          photoUrl: firebaseUser.photoURL,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );
        await userRef.set({
          ...user.toMap(),
          'isProfileComplete': true,
        });
        await _firestore.collection('players').doc(firebaseUser.uid).set({
          'playerId': firebaseUser.uid,
          'parentId': '',
          'name': name,
          if (firebaseUser.photoURL != null) 'avatarUrl': firebaseUser.photoURL,
          'points': 0,
          'rank': 0,
          'championshipWins': 0,
          'tournamentPoints': 0,
          'level': LevelModel.getLevel(0).title,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } else if (userDoc.data()?['isActive'] == false) {
        await _auth.signOut();
        throw FirebaseAuthException(
          code: 'user-disabled',
          message: 'This account has been deactivated. Please contact support.',
        );
      } else {
        await userRef.update({'lastLoginAt': FieldValue.serverTimestamp()});
      }
    }
    return credential;
  }

  Future<UserCredential> signUp({
    required String name,
    required String email,
    required String phone,
    required String password,
    required UserRole role,
    String? city,
    List<String>? sports,
    String? specialization,
    int? experience,
    double? hourlyRate,
    String? bio,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final uid = credential.user!.uid;
    final user = UserModel(
      uid: uid,
      email: email,
      name: name,
      phone: phone,
      role: role,
      city: city,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await _firestore.collection('users').doc(uid).set({
      ...user.toMap(),
      'isProfileComplete': true,
      'sports': ?(sports != null && sports.isNotEmpty ? sports : null),
      'specialization': ?specialization,
      'experience': ?experience,
      'hourlyRate': ?hourlyRate,
      'bio': ?bio,
    });

    if (role == UserRole.coach) {
      await _firestore.collection('coaches').doc(uid).set({
        'coachId': uid,
        'name': name,
        'email': email,
        'phone': phone,
        'city': city,
        'sports': sports ?? [],
        'specialization': specialization ?? (sports != null && sports.isNotEmpty ? sports.first : 'General Coaching'),
        'experience': experience ?? 0,
        'hourlyRate': hourlyRate ?? 500.0,
        'bio': bio ?? '',
        'isSubscribed': false,
        'subscriptionTier': 'Starter',
        'rating': 5.0,
        'totalReviews': 0,
        'isVerified': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    if (role == UserRole.academy) {
      await _firestore.collection('academies').doc(uid).set({
        'academyId': uid,
        'name': name,
        'email': email,
        'phone': phone,
        'city': city,
        'reputationPoints': 0,
        'coachPlacements': 0,
        'totalStudents': 0,
        'isVerified': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    if (role == UserRole.player) {
      await _firestore.collection('players').doc(uid).set({
        'playerId': uid,
        'parentId': '',
        'name': name,
        'points': 0,
        'rank': 0,
        'championshipWins': 0,
        'tournamentPoints': 0,
        'level': LevelModel.getLevel(0).title,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    return credential;
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> sendPasswordResetEmail(String email) =>
      _auth.sendPasswordResetEmail(email: email);

  Future<UserModel?> getUserProfile(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (!doc.exists) return null;
    return UserModel.fromDoc(doc);
  }

  Future<void> updateProfile(String uid, Map<String, dynamic> data) async {
    data['updatedAt'] = FieldValue.serverTimestamp();
    await _firestore.collection('users').doc(uid).update(data);
  }

  Future<void> setUserRole(String uid, UserRole role) =>
      updateProfile(uid, {'role': role.name});

  Future<void> toggleUserActive(String uid, bool isActive) =>
      updateProfile(uid, {'isActive': isActive});

  Future<String?> uploadProfilePhoto(String uid, String filePath) async {
    try {
      final ref = _storage.ref('profile_photos/$uid');
      await ref.putFile(File(filePath));
      final url = await ref.getDownloadURL();
      await updateProfile(uid, {'photoUrl': url});
      return url;
    } catch (e) {
      return null;
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> getUsers() {
    return _firestore.collection('users').orderBy('createdAt', descending: true).snapshots();
  }

  Future<void> updatePassword(String currentPassword, String newPassword) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) throw Exception('User not logged in');
    final cred = EmailAuthProvider.credential(email: user.email!, password: currentPassword);
    await user.reauthenticateWithCredential(cred);
    await user.updatePassword(newPassword);
  }

  /// Sends an email verification link to the current user.
  Future<void> sendEmailVerification() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not logged in');
    await user.sendEmailVerification();
  }

  /// Refreshes the current user so `emailVerified` reflects the latest state.
  Future<void> reloadCurrentUser() async {
    final user = _auth.currentUser;
    if (user != null) await user.reload();
  }

  /// Permanently deletes the account after re-authenticating with the current
  /// password. Removes the auth user plus the users / players / coaches /
  /// academies documents and the profile photo.
  Future<void> deleteAccount(String currentPassword) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) throw Exception('User not logged in');
    final cred = EmailAuthProvider.credential(email: user.email!, password: currentPassword);
    await user.reauthenticateWithCredential(cred);

    final uid = user.uid;
    final batch = _firestore.batch();
    for (final col in ['users', 'players', 'coaches', 'academies', 'availability']) {
      batch.delete(_firestore.collection(col).doc(uid));
    }

    // Clean up associated user records without failing if empty
    Future<void> deleteMatches(String collection, String field) async {
      try {
        final snap = await _firestore.collection(collection).where(field, isEqualTo: uid).get();
        for (final doc in snap.docs) {
          batch.delete(doc.reference);
        }
      } catch (_) {}
    }

    await Future.wait([
      deleteMatches('notifications', 'userId'),
      deleteMatches('follows', 'followerId'),
      deleteMatches('follows', 'followedId'),
      deleteMatches('coachMilestones', 'coachId'),
      deleteMatches('family_invites', 'parentId'),
      deleteMatches('availability', 'coachId'),
    ]);

    await batch.commit();
    try {
      await _storage.ref('profile_photos/$uid').delete();
    } catch (_) {
      // Ignore missing photo.
    }
    await user.delete();
  }

  // --- Coupon Management ---

  Stream<QuerySnapshot<Map<String, dynamic>>> getCoupons() {
    return _firestore.collection('coupons').orderBy('createdAt', descending: true).snapshots();
  }

  Future<void> addCoupon({
    required String code,
    required String discount,
    required String eligibility,
  }) async {
    final normalizedCode = code.trim().toUpperCase();
    final isPercent = discount.contains('%');
    final numericMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(discount);
    final numericValue = numericMatch != null
        ? (double.tryParse(numericMatch.group(1)!) ?? 50.0)
        : 50.0;

    await _firestore.collection('coupons').doc(normalizedCode).set({
      'code': normalizedCode,
      'discount': discount,
      'type': isPercent ? 'percentage' : 'flat',
      'value': numericValue,
      'eligibility': eligibility,
      'status': 'Active',
      'isActive': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> toggleCouponStatus(String couponId, bool isActive) async {
    await _firestore.collection('coupons').doc(couponId).update({
      'isActive': isActive,
      'status': isActive ? 'Active' : 'Expired',
    });
  }

  Future<void> deleteCoupon(String couponId) async {
    await _firestore.collection('coupons').doc(couponId).delete();
  }

  // --- Admin Task Management ---

  Stream<QuerySnapshot<Map<String, dynamic>>> getAdminTasks() {
    return _firestore.collection('adminTasks').orderBy('createdAt', descending: true).snapshots();
  }

  Future<void> addAdminTask({
    required String title,
    required String status,
    required String priority,
  }) async {
    await _firestore.collection('adminTasks').add({
      'title': title,
      'status': status,
      'priority': priority,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // --- Active Users ---

  Future<int> getActiveUsersCount() async {
    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));
    final snap = await _firestore
        .collection('users')
        .where('lastLoginAt', isGreaterThan: Timestamp.fromDate(thirtyDaysAgo))
        .get();
    return snap.docs.length;
  }

  Stream<int> activeUsersStream() {
    return _firestore
        .collection('users')
        .where('lastLoginAt', isGreaterThan: Timestamp.fromDate(
          DateTime.now().subtract(const Duration(days: 30)),
        ))
        .snapshots()
        .map((snap) => snap.docs.length);
  }
}
