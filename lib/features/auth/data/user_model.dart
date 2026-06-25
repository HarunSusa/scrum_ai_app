enum UserRole { developer, scrumMaster, productOwner }

class UserModel {
  final String id;
  final String fullName;
  final UserRole role;

  UserModel({
    required this.id,
    required this.fullName,
    required this.role,
  });

  
  factory UserModel.fromJson(Map<String, dynamic> json) {
    UserRole mapiraniRole;
    
    switch (json['role']) {
      case 'scrum_master':
        mapiraniRole = UserRole.scrumMaster;
        break;
      case 'product_owner':
        mapiraniRole = UserRole.productOwner;
        break;
      case 'developer':
      default:
        mapiraniRole = UserRole.developer; 
        break;
    }

    return UserModel(
      id: json['id'],
      fullName: json['full_name'] ?? 'Neznani korisnik',
      role: mapiraniRole,
    );
  }

  
  String get roleString {
    switch (role) {
      case UserRole.scrumMaster:
        return 'scrum_master';
      case UserRole.productOwner:
        return 'product_owner';
      case UserRole.developer:
        return 'developer';
    }
  }
}