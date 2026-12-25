import 'package:url_launcher/url_launcher.dart';

import '../views/safety_help.dart';

abstract class CampusDialer {
  Future<void> open(String number);
}

class DeviceCampusDialer implements CampusDialer {
  @override
  Future<void> open(String number) async {
    if (!RegExp(r'^\+?[0-9]{3,15}$').hasMatch(number)) {
      throw ArgumentError('Invalid telephone number.');
    }
    if (!await launchUrl(Uri(scheme: 'tel', path: number))) {
      throw StateError('Dialer unavailable.');
    }
  }
}

List<CampusHelpContact> officialCampusContacts({CampusDialer? dialer}) {
  final phone = dialer ?? DeviceCampusDialer();
  return [
    CampusHelpContact(
      name: 'Malaysia emergency services',
      nameKey: 'emergencyServices',
      details: '999',
      number: '999',
      detailsKey: 'emergencyContactDetails',
      sourceUrl: 'https://educationmalaysia.gov.my/living-in-malaysia/tips-on-everyday-life/safety-and-security',
      onContact: () => phone.open('999'),
    ),
    CampusHelpContact(
      name: 'UTS Maintenance and Security office',
      nameKey: 'campusSecurityOffice',
      details: '000-000 0000',
      number: '0000000000',
      isMock: true,
    ),
    CampusHelpContact(
      name: 'UTS Safety, Health and Environment office',
      nameKey: 'campusSafetyOffice',
      details: '000-000 0001',
      number: '0000000001',
      isMock: true,
    ),
  ];
}
