class UserProfile {
  final String id; final String name; final int age; final String mobile; final String email;
  const UserProfile({required this.id, required this.name, required this.age, required this.mobile, required this.email});
  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    id: '${j['id'] ?? ''}', name: '${j['name'] ?? ''}',
    age: (j['age'] as num?)?.toInt() ?? 0,
    mobile: '${j['mobile'] ?? ''}', email: '${j['email'] ?? ''}');
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'age': age, 'mobile': mobile, 'email': email};
}
