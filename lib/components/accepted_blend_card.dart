import 'package:daylist/components/blend_member_card.dart';
import 'package:daylist/components/profile_avatar.dart';
import 'package:daylist/services/blend_service.dart';
import 'package:material_ui/material_ui.dart';

class AcceptedBlendCard extends StatelessWidget {
  const AcceptedBlendCard({
    super.key,
    required this.connection,
    required this.onTap,
  });

  final BlendConnection connection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: BlendMemberCard(
            title: 'You',
            avatar: ProfileAvatar(
              username: 'You',
              avatar: connection.myAvatar,
              radius: 14,
            ),
            subtitle: connection.myPreviewEvent ?? 'Nothing scheduled',
            onTap: onTap,
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Text('–', style: TextStyle(fontSize: 22)),
        ),
        Expanded(
          child: BlendMemberCard(
            title: connection.otherUsername,
            avatar: ProfileAvatar(
              username: connection.otherUsername,
              avatar: connection.otherAvatar,
              radius: 14,
            ),
            subtitle: connection.otherPreviewEvent ?? 'Nothing scheduled',
            onTap: onTap,
          ),
        ),
      ],
    );
  }
}
