// Project-specific graduation design rules requested by the user.
String graduationDesignInstructions(Map<String, String> answers) {
  final cap = answers['Graduation cap'] == 'Yes';
  final brooch = answers['Graduation brooch'] == 'Yes';
  final stole = answers['Graduation stole'] == 'Yes';
  // FV | Keep the graduation gown plain and long-sleeved
  return 'ACADEMIC GRADUATION OUTFIT: a loose, long academic gown with full-length long sleeves, '
      'covering the arms. ${answers['Gown style'] == 'Open academic gown' ? 'Open front over a plain fully covering long-sleeved ${answers['Under-gown outfit'] ?? 'outfit'}, in ${answers['Under-gown colour'] ?? 'a coordinated colour'}. Keep this selected inner outfit visible through the open front.' : 'Closed academic gown with a plain front.'} '
      'Use ${answers['Fabric'] ?? 'matte crepe'} with realistic drape. NO embroidery, lace, sequins or beading. '
      '${cap ? 'Include a matching square mortarboard with tassel worn on the mannequin head.' : 'No mortarboard or graduation cap.'} '
      '${brooch ? 'Attach one ${answers['Brooch colour'] ?? 'Gold'} graduation brooch to the chest; this is a removable pin, not embroidery.' : 'No brooch or pin.'} '
      '${stole ? 'Add a plain ${answers['Stole colour'] ?? 'coordinated'} graduation stole over both shoulders.' : 'No stole, sash or hood.'} '
      'No invented university insignia, logos or text. Preserve the gown construction and selected colours.';
}
