import 'package:clinigoo_pro/core/widgets/profile_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows initials when there is no avatar URL', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ProfileAvatar(avatarUrl: null, initials: 'SB')),
    );

    expect(find.text('SB'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('loads the avatar image from the resolved URL', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ProfileAvatar(
          avatarUrl: 'professional_avatars/1/photo.jpg',
          initials: 'SB',
        ),
      ),
    );
    await tester.pump();

    final image = tester.widget<Image>(find.byType(Image));
    final provider = image.image as NetworkImage;
    expect(provider.url, contains('/storage/professional_avatars/1/photo.jpg'));
  });
}
