import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/typography.dart';
import '../../core/widgets/widgets.dart';

enum InfoKind {
  help('help_support'),
  about('about_qnow'),
  privacy('privacy'),
  terms('terms');

  const InfoKind(this.titleKey);
  final String titleKey;
}

typedef _Section = (String, String);

class InfoPage extends StatelessWidget {
  const InfoPage({super.key, required this.kind});
  final InfoKind kind;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final sections = _content[kind]![lang] ?? _content[kind]!['en']!;
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 36),
        children: [
          Text(context.t(kind.titleKey), style: QText.displayLarge),
          const SizedBox(height: 20),
          for (final (title, body) in sections) ...[
            QCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: QText.heading),
                  const SizedBox(height: 6),
                  Text(body, style: QText.body.copyWith(color: QColors.inkSoft)),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (kind == InfoKind.about) ...[
            const SizedBox(height: 12),
            const Center(child: Wordmark(size: 40)),
            const SizedBox(height: 6),
            Center(child: Text(context.t('tagline'), style: QText.secondary)),
          ],
        ],
      ),
    );
  }
}

const Map<InfoKind, Map<String, List<_Section>>> _content = {
  InfoKind.help: {
    'en': [
      (
        'How do I join a queue?',
        'Open "Available Queues", pick a place on the map or in the list and tap "Join queue". Your place then appears under "Joined Queues".',
      ),
      (
        'When will I be notified?',
        'You get an alert when two people or fewer are ahead of you, and another when the business calls you. Keep notifications allowed for QNow and the "Notify me" option on.',
      ),
      ('How many queues can I join?', 'Up to three at the same time, one place per queue.'),
      (
        'I run a business. How do I start?',
        'Create a business account, set your location so customers find you on the map, then add a queue. Use "Call" and "Serve" as people come to the counter, and "Add customer" for walk-ins.',
      ),
      ('Something is wrong', 'Pull down on any list to refresh. If it persists, sign out and back in.'),
    ],
    'fr': [
      (
        'Comment rejoindre une file ?',
        'Ouvrez « Files disponibles », choisissez un lieu sur la carte ou dans la liste, puis touchez « Rejoindre la file ». Votre place apparaît ensuite dans « Mes files ».',
      ),
      (
        'Quand serai-je prévenu ?',
        'Vous recevez une alerte quand il reste deux personnes ou moins devant vous, puis une autre quand le commerce vous appelle. Laissez les notifications activées pour QNow.',
      ),
      ('Combien de files puis-je rejoindre ?', 'Jusqu\'à trois en même temps, une place par file.'),
      (
        'Je tiens un commerce. Par où commencer ?',
        'Créez un compte commerce, placez votre adresse sur la carte, puis ajoutez une file. Utilisez « Appeler » et « Servir » au comptoir, et « Ajouter un client » pour les clients sur place.',
      ),
      (
        'Un problème ?',
        'Tirez la liste vers le bas pour actualiser. Si cela continue, déconnectez-vous puis reconnectez-vous.',
      ),
    ],
    'ar': [
      (
        'كيف أنضم إلى طابور؟',
        'افتح «الطوابير المتاحة»، اختر مكانًا من الخريطة أو القائمة ثم اضغط «انضم إلى الطابور». سيظهر مكانك في «طوابيري».',
      ),
      (
        'متى سيصلني إشعار؟',
        'يصلك تنبيه عندما يبقى أمامك شخصان أو أقل، وتنبيه آخر عندما يناديك المحل. أبقِ الإشعارات مفعّلة لتطبيق QNow.',
      ),
      ('كم طابورًا يمكنني الانضمام إليه؟', 'حتى ثلاثة طوابير في الوقت نفسه، ومكان واحد في كل طابور.'),
      (
        'لدي محل، كيف أبدأ؟',
        'أنشئ حساب محل، حدّد موقعك على الخريطة ثم أضف طابورًا. استعمل «نادِ» و«تمت الخدمة» عند الشباك، و«إضافة زبون» للزبائن الحاضرين.',
      ),
      ('هناك مشكلة؟', 'اسحب القائمة إلى الأسفل للتحديث. إذا استمرت المشكلة، سجّل الخروج ثم ادخل من جديد.'),
    ],
  },
  InfoKind.about: {
    'en': [
      (
        'Skip the line, keep your place',
        'QNow replaces the physical line. Businesses open queues and serve people one by one; customers join from their phone, watch their place move in real time and get a notification when their turn comes.',
      ),
      (
        'Built with',
        'Flutter and Bloc on the phone, Supabase for accounts, data, realtime updates and push delivery through Firebase Cloud Messaging. Available in English, French and Arabic.',
      ),
      ('Team', 'Started as an ENSIA student project by a team of four, and rebuilt as QNow 2.0.'),
    ],
    'fr': [
      (
        'Évitez la file, gardez votre place',
        'QNow remplace la file d\'attente physique. Les commerces ouvrent des files et servent les clients un par un ; les clients rejoignent depuis leur téléphone, suivent leur place en direct et sont prévenus quand leur tour arrive.',
      ),
      (
        'Conçu avec',
        'Flutter et Bloc sur le téléphone, Supabase pour les comptes, les données, le temps réel et l\'envoi des notifications via Firebase Cloud Messaging. Disponible en anglais, français et arabe.',
      ),
      ('Équipe', 'Né d\'un projet d\'étudiants de l\'ENSIA à quatre, puis reconstruit en QNow 2.0.'),
    ],
    'ar': [
      (
        'تجاوز الطابور واحتفظ بمكانك',
        'يعوّض QNow الطابور التقليدي. تفتح المحلات طوابير وتخدم الزبائن واحدًا تلو الآخر، وينضم الزبائن من هواتفهم ويتابعون مكانهم مباشرة ويصلهم إشعار عند حلول دورهم.',
      ),
      (
        'التقنيات',
        'Flutter وBloc على الهاتف، وSupabase للحسابات والبيانات والتحديث المباشر وإرسال الإشعارات عبر Firebase Cloud Messaging. متوفر بالعربية والفرنسية والإنجليزية.',
      ),
      ('الفريق', 'بدأ كمشروع طلبة في ENSIA من أربعة أعضاء، ثم أعيد بناؤه في QNow 2.0.'),
    ],
  },
  InfoKind.privacy: {
    'en': [
      (
        'What we store',
        'Your name, email, optional phone number and language; the queues you join and when. Business accounts also store the business name, category, address and map location, which are visible to signed-in users.',
      ),
      (
        'Who sees what',
        'A business sees the name (and phone, if given) of people in its own queues only. Customers never see each other. Passwords are handled by Supabase Auth and are never stored by QNow in readable form.',
      ),
      ('Location', 'Your location is used on your phone to show nearby queues and is not saved on our servers.'),
      (
        'Notifications',
        'If you allow notifications, a device token is stored so we can tell you when your turn is near. It is removed when you sign out.',
      ),
      (
        'Retention and deletion',
        'Finished queue entries and notifications are deleted after 30 days. "Delete account" in your account page removes your account and data immediately.',
      ),
    ],
    'fr': [
      (
        'Ce que nous conservons',
        'Votre nom, e-mail, numéro de téléphone facultatif et langue ; les files rejointes et quand. Les comptes commerce enregistrent aussi le nom, la catégorie, l\'adresse et la position du commerce, visibles par les utilisateurs connectés.',
      ),
      (
        'Qui voit quoi',
        'Un commerce voit uniquement le nom (et le téléphone s\'il est fourni) des personnes dans ses propres files. Les clients ne se voient jamais entre eux. Les mots de passe sont gérés par Supabase Auth et ne sont jamais conservés en clair par QNow.',
      ),
      (
        'Localisation',
        'Votre position sert sur votre téléphone à afficher les files proches ; elle n\'est pas enregistrée sur nos serveurs.',
      ),
      (
        'Notifications',
        'Si vous les autorisez, un identifiant d\'appareil est conservé pour vous prévenir quand votre tour approche. Il est supprimé à la déconnexion.',
      ),
      (
        'Conservation et suppression',
        'Les passages terminés et les notifications sont supprimés après 30 jours. « Supprimer le compte » efface immédiatement votre compte et vos données.',
      ),
    ],
    'ar': [
      (
        'ما الذي نحفظه',
        'اسمك وبريدك الإلكتروني ورقم هاتفك الاختياري ولغتك، والطوابير التي انضممت إليها وتوقيتها. وتحفظ حسابات المحلات أيضًا اسم المحل وفئته وعنوانه وموقعه، وهي ظاهرة للمستخدمين المسجلين.',
      ),
      (
        'من يرى ماذا',
        'يرى المحل فقط اسم (ورقم هاتف، إن وُجد) الأشخاص في طوابيره. لا يرى الزبائن بعضهم بعضًا. كلمات المرور تديرها Supabase Auth ولا يحفظها QNow بشكل مقروء.',
      ),
      ('الموقع', 'يُستعمل موقعك على هاتفك لعرض الطوابير القريبة ولا يُحفظ على خوادمنا.'),
      ('الإشعارات', 'إذا سمحت بالإشعارات، يُحفظ معرّف الجهاز لإعلامك باقتراب دورك، ويُحذف عند تسجيل الخروج.'),
      (
        'المدة والحذف',
        'تُحذف الطوابير المنتهية والإشعارات بعد 30 يومًا. ويحذف خيار «حذف الحساب» حسابك وبياناتك فورًا.',
      ),
    ],
  },
  InfoKind.terms: {
    'en': [
      (
        'Using QNow',
        'QNow helps you hold a place in a business\'s line. Waiting times are estimates; the business decides the order in which people are served.',
      ),
      (
        'Fair use',
        'Join only queues you intend to attend, at most three at a time. Businesses may remove people who do not show up.',
      ),
      (
        'Business accounts',
        'Businesses are responsible for the accuracy of their name, address and queue information and for how they serve customers.',
      ),
      ('Availability', 'The service is provided as is, without guarantee of uninterrupted availability.'),
    ],
    'fr': [
      (
        'Utiliser QNow',
        'QNow vous aide à garder votre place dans la file d\'un commerce. Les temps d\'attente sont des estimations ; le commerce décide de l\'ordre de passage.',
      ),
      (
        'Usage loyal',
        'Ne rejoignez que les files où vous comptez vous rendre, trois au maximum à la fois. Les commerces peuvent retirer les personnes absentes.',
      ),
      (
        'Comptes commerce',
        'Les commerces sont responsables de l\'exactitude de leur nom, adresse et informations de file, ainsi que de la façon dont ils servent leurs clients.',
      ),
      ('Disponibilité', 'Le service est fourni tel quel, sans garantie de disponibilité ininterrompue.'),
    ],
    'ar': [
      (
        'استعمال QNow',
        'يساعدك QNow على حجز مكانك في طابور المحل. أوقات الانتظار تقديرية، والمحل هو من يحدد ترتيب الخدمة.',
      ),
      (
        'الاستعمال العادل',
        'انضم فقط إلى الطوابير التي تنوي الحضور إليها، ثلاثة على الأكثر في الوقت نفسه. يمكن للمحلات إزالة من لا يحضر.',
      ),
      ('حسابات المحلات', 'المحلات مسؤولة عن صحة اسمها وعنوانها ومعلومات طوابيرها وعن طريقة خدمة زبائنها.'),
      ('التوفر', 'تُقدَّم الخدمة كما هي دون ضمان توفرها بشكل متواصل.'),
    ],
  },
};
