enum AvatarGender {
  // FV | Map each selection to the AI subject
  female('woman'),
  male('man');

  const AvatarGender(this.subject);
  final String subject;
}
