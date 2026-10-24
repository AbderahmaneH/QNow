// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Rendez-vous';

  @override
  String get ok => 'OK';

  @override
  String get cancel => 'Annuler';

  @override
  String get save => 'Enregistrer';

  @override
  String get delete => 'Supprimer';

  @override
  String get edit => 'Modifier';

  @override
  String get add => 'Ajouter';

  @override
  String get close => 'Fermer';

  @override
  String get retry => 'Réessayer';

  @override
  String get back => 'Retour';

  @override
  String get next => 'Suivant';

  @override
  String get done => 'Terminé';

  @override
  String get continueLabel => 'Continuer';

  @override
  String get search => 'Rechercher';

  @override
  String get loading => 'Chargement…';

  @override
  String get optional => 'Facultatif';

  @override
  String get required => 'Obligatoire';

  @override
  String get keep => 'Garder';

  @override
  String get saved => 'Enregistré';

  @override
  String get copy => 'Copier';

  @override
  String get share => 'Partager';

  @override
  String get today => 'Aujourd’hui';

  @override
  String get tomorrow => 'Demain';

  @override
  String get everyone => 'Tout le monde';

  @override
  String get anyone => 'Sans préférence';

  @override
  String get errorGeneric => 'Une erreur est survenue. Veuillez réessayer.';

  @override
  String get errorNetwork =>
      'Pas de connexion. Vérifiez internet et réessayez.';

  @override
  String get errNotAuthorized => 'Vous n’avez pas accès à cet élément.';

  @override
  String get errSlotUnavailable =>
      'Ce créneau n’est plus libre. Choisissez-en un autre.';

  @override
  String get errPlanLimitStaff =>
      'Votre formule ne permet pas d’ajouter plus de membres.';

  @override
  String get errPlanLimitAppointments =>
      'La limite mensuelle de rendez-vous de votre formule est atteinte.';

  @override
  String get errSubscriptionInactive =>
      'Votre abonnement n’est pas actif. Les nouvelles réservations sont suspendues.';

  @override
  String get errLastOwner =>
      'Un établissement doit avoir au moins un propriétaire.';

  @override
  String get errInvalidStart => 'Cet horaire de début n’est pas autorisé.';

  @override
  String get errStaffNotAvailable =>
      'Cette personne ne propose pas cette prestation.';

  @override
  String get errAppointmentNotActive =>
      'Ce rendez-vous ne peut plus être modifié.';

  @override
  String get errSlugTaken => 'Ce lien est déjà pris. Essayez-en un autre.';

  @override
  String get errTooManyBusinesses =>
      'Vous avez atteint le nombre d’établissements que vous pouvez créer.';

  @override
  String get errDuplicateCustomer =>
      'Un client avec ce téléphone ou cet e-mail existe déjà.';

  @override
  String get errInvalidValue =>
      'Certaines valeurs ne sont pas valides. Vérifiez le formulaire.';

  @override
  String get errOverlap => 'Cette plage chevauche une autre plage horaire.';

  @override
  String get errInvalidCredentials => 'E-mail ou mot de passe incorrect.';

  @override
  String get errEmailNotConfirmed => 'Confirmez d’abord votre adresse e-mail.';

  @override
  String get errWeakPassword =>
      'Choisissez un mot de passe plus solide : au moins 8 caractères avec des lettres et des chiffres.';

  @override
  String get errEmailTaken => 'Un compte existe déjà avec cet e-mail.';

  @override
  String get errInvalidCode => 'Ce code est incorrect ou a expiré.';

  @override
  String get errRateLimited => 'Trop de tentatives. Patientez un instant.';

  @override
  String get welcomeTitle => 'Réservations et rappels pour votre établissement';

  @override
  String get welcomeSubtitle =>
      'Vos clients réservent en ligne, les rappels partent tout seuls et vous voyez votre journée d’un coup d’œil.';

  @override
  String get signIn => 'Se connecter';

  @override
  String get signUp => 'Créer un compte';

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Mot de passe';

  @override
  String get fullName => 'Nom complet';

  @override
  String get forgotPassword => 'Mot de passe oublié ?';

  @override
  String get noAccount => 'Nouveau ? Créez un compte';

  @override
  String get haveAccount => 'Déjà un compte ? Connectez-vous';

  @override
  String get passwordHint =>
      'Au moins 8 caractères, avec des lettres et des chiffres';

  @override
  String get invalidEmail => 'Saisissez une adresse e-mail valide.';

  @override
  String get verifyTitle => 'Vérifiez vos e-mails';

  @override
  String verifyBody(String email) {
    return 'Nous avons envoyé un code à 6 chiffres à $email.';
  }

  @override
  String get code => 'Code';

  @override
  String get verify => 'Vérifier';

  @override
  String get resendCode => 'Recevoir un nouveau code';

  @override
  String get codeSent => 'Un nouveau code est en route.';

  @override
  String get resetTitle => 'Réinitialiser le mot de passe';

  @override
  String get resetBody =>
      'Saisissez votre e-mail, nous vous enverrons un code.';

  @override
  String get sendCode => 'Envoyer le code';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get setPassword => 'Enregistrer le mot de passe';

  @override
  String get passwordUpdated => 'Mot de passe mis à jour.';

  @override
  String get onboardingTitle => 'Créez votre établissement';

  @override
  String get onboardingStepType => 'Quel type d’activité ?';

  @override
  String get onboardingStepDetails => 'Votre établissement';

  @override
  String get onboardingStepHours => 'Quand êtes-vous ouvert ?';

  @override
  String get businessTypeBarber => 'Barbier';

  @override
  String get businessTypeSalon => 'Salon de beauté';

  @override
  String get businessTypeClinic => 'Cabinet médical';

  @override
  String get businessTypeTutor => 'Cours particuliers';

  @override
  String get businessTypeMechanic => 'Garage';

  @override
  String get businessTypeOther => 'Autre';

  @override
  String get businessName => 'Nom de l’établissement';

  @override
  String get phone => 'Téléphone';

  @override
  String get phoneHint => 'ex. 0551 23 45 67 ou +213 551 23 45 67';

  @override
  String get invalidPhone => 'Vérifiez le numéro de téléphone.';

  @override
  String get address => 'Adresse';

  @override
  String get city => 'Ville';

  @override
  String get country => 'Pays';

  @override
  String get timezone => 'Fuseau horaire';

  @override
  String get currency => 'Devise';

  @override
  String get messageLanguage => 'Langue des messages aux clients';

  @override
  String get description => 'Description';

  @override
  String get opensAt => 'Ouverture';

  @override
  String get closesAt => 'Fermeture';

  @override
  String get closed => 'Fermé';

  @override
  String get createBusiness => 'Créer mon établissement';

  @override
  String get onboardingDoneTitle =>
      'Vous êtes prêt à recevoir des réservations';

  @override
  String get onboardingDoneBody =>
      'Partagez ce lien avec vos clients. Nous avons ajouté quelques prestations, modifiables dans Réglages.';

  @override
  String get goToDashboard => 'Aller au tableau de bord';

  @override
  String get pinOnMap => 'Placer sur la carte';

  @override
  String get useMyLocation => 'Utiliser ma position';

  @override
  String get mapHint => 'Touchez la carte pour placer votre établissement.';

  @override
  String get tabToday => 'Aujourd’hui';

  @override
  String get tabCalendar => 'Agenda';

  @override
  String get tabCustomers => 'Clients';

  @override
  String get tabSettings => 'Réglages';

  @override
  String todayCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rendez-vous aujourd’hui',
      one: '1 rendez-vous aujourd’hui',
      zero: 'Aucun rendez-vous aujourd’hui',
    );
    return '$_temp0';
  }

  @override
  String remainingToday(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Encore $count à venir',
      one: 'Encore 1 à venir',
      zero: 'Plus rien aujourd’hui',
    );
    return '$_temp0';
  }

  @override
  String get upcomingWeek => '7 prochains jours';

  @override
  String get noShowRate => 'Taux d’absence (30 jours)';

  @override
  String get revenue30 => 'Chiffre d’affaires estimé (30 jours)';

  @override
  String get pendingConfirmation => 'En attente de votre confirmation';

  @override
  String get newCustomers30 => 'Nouveaux clients (30 jours)';

  @override
  String failedMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages n’ont pas pu être envoyés cette semaine',
      one: '1 message n’a pas pu être envoyé cette semaine',
    );
    return '$_temp0';
  }

  @override
  String get todaySchedule => 'Programme du jour';

  @override
  String get nothingToday => 'Rien de prévu aujourd’hui.';

  @override
  String get yourBookingLink => 'Votre lien de réservation';

  @override
  String get linkCopied => 'Lien copié';

  @override
  String shareMessage(String name, String link) {
    return 'Prenez rendez-vous chez $name : $link';
  }

  @override
  String trialEndsIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Votre essai gratuit se termine dans $days jours',
      one: 'Votre essai gratuit se termine demain',
      zero: 'Votre essai gratuit se termine aujourd’hui',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionInactive =>
      'Votre abonnement n’est pas actif : vos clients ne peuvent plus réserver en ligne. Contactez-nous pour continuer.';

  @override
  String get newAppointment => 'Nouveau rendez-vous';

  @override
  String get noAppointmentsDay => 'Aucun rendez-vous ce jour-là.';

  @override
  String get previousDay => 'Jour précédent';

  @override
  String get nextDay => 'Jour suivant';

  @override
  String get pickDate => 'Choisir une date';

  @override
  String get statusPending => 'En attente';

  @override
  String get statusConfirmed => 'Confirmé';

  @override
  String get statusCancelled => 'Annulé';

  @override
  String get statusCompleted => 'Terminé';

  @override
  String get statusNoShow => 'Absent';

  @override
  String get bookedOnline => 'Réservé en ligne';

  @override
  String get markConfirmed => 'Confirmer';

  @override
  String get markCompleted => 'Marquer terminé';

  @override
  String get markNoShow => 'Marquer absent';

  @override
  String get restore => 'Rétablir';

  @override
  String get cancelAppointment => 'Annuler le rendez-vous';

  @override
  String get cancelReason => 'Motif (facultatif)';

  @override
  String get cancelConfirmTitle => 'Annuler ce rendez-vous ?';

  @override
  String get cancelConfirmBody =>
      'Le client sera prévenu s’il reçoit des rappels.';

  @override
  String get reschedule => 'Déplacer';

  @override
  String get callCustomer => 'Appeler';

  @override
  String get whatsappCustomer => 'WhatsApp';

  @override
  String get internalNote => 'Note privée';

  @override
  String get internalNoteHint => 'Visible uniquement par votre équipe';

  @override
  String get customerNote => 'Note du client';

  @override
  String get customerConfirmed => 'Le client a confirmé sa venue';

  @override
  String get appointmentUpdated => 'Rendez-vous mis à jour';

  @override
  String get messages => 'Messages';

  @override
  String get msgBookingConfirmed => 'Confirmation';

  @override
  String get msgBookingReceived => 'Demande reçue';

  @override
  String msgReminder(String when) {
    return 'Rappel $when avant';
  }

  @override
  String get msgRescheduled => 'Nouvel horaire';

  @override
  String get msgCancelled => 'Annulation';

  @override
  String get msgStaff => 'Notification équipe';

  @override
  String get msgStatusQueued => 'Programmé';

  @override
  String get msgStatusSending => 'Envoi…';

  @override
  String get msgStatusSent => 'Envoyé';

  @override
  String get msgStatusDelivered => 'Distribué';

  @override
  String get msgStatusFailed => 'Échec';

  @override
  String get msgStatusCancelled => 'Plus nécessaire';

  @override
  String get history => 'Historique';

  @override
  String get customer => 'Client';

  @override
  String get searchCustomers => 'Rechercher par nom ou téléphone';

  @override
  String get newCustomer => 'Nouveau client';

  @override
  String get service => 'Prestation';

  @override
  String get withStaff => 'Avec';

  @override
  String get date => 'Date';

  @override
  String get time => 'Heure';

  @override
  String get noSlots => 'Aucun créneau libre ce jour-là.';

  @override
  String get outsideHours => 'Réserver hors disponibilités';

  @override
  String get outsideHoursHint =>
      'Ignore les horaires d’ouverture et les pauses. Les doubles réservations restent impossibles.';

  @override
  String get pickTime => 'Choisir une heure';

  @override
  String get book => 'Réserver';

  @override
  String get appointmentBooked => 'Rendez-vous enregistré';

  @override
  String get customersEmpty => 'Pas encore de clients';

  @override
  String get customersEmptyHint =>
      'Les clients apparaissent ici quand ils réservent, ou ajoutez-les vous-même.';

  @override
  String get addCustomer => 'Ajouter un client';

  @override
  String get editCustomer => 'Modifier le client';

  @override
  String get reminderChannel => 'Rappels par';

  @override
  String get channelSms => 'SMS';

  @override
  String get channelWhatsapp => 'WhatsApp';

  @override
  String get channelEmail => 'E-mail';

  @override
  String get channelNone => 'Pas de rappel';

  @override
  String get businessDefault => 'Par défaut de l’établissement';

  @override
  String get notes => 'Notes';

  @override
  String get upcoming => 'À venir';

  @override
  String get past => 'Passés';

  @override
  String get noAppointments => 'Pas encore de rendez-vous.';

  @override
  String get removeCustomer => 'Retirer le client';

  @override
  String removeCustomerConfirm(String name) {
    return 'Retirer $name ? Ses rendez-vous passés sont conservés.';
  }

  @override
  String get channelNeedsPhone =>
      'Les rappels par SMS et WhatsApp nécessitent un numéro de téléphone.';

  @override
  String get channelNeedsEmail =>
      'Les rappels par e-mail nécessitent une adresse e-mail.';

  @override
  String get settingsBusiness => 'Profil de l’établissement';

  @override
  String get settingsBookingRules => 'Réservation en ligne';

  @override
  String get settingsReminders => 'Rappels';

  @override
  String get settingsHours => 'Horaires d’ouverture';

  @override
  String get settingsClosures => 'Fermetures et jours fériés';

  @override
  String get settingsServices => 'Prestations';

  @override
  String get settingsTeam => 'Équipe';

  @override
  String get settingsSubscription => 'Abonnement';

  @override
  String get settingsLanguage => 'Langue de l’application';

  @override
  String get settingsAccount => 'Compte';

  @override
  String get settingsAbout => 'À propos';

  @override
  String get settingsHelp => 'Aide';

  @override
  String get settingsPrivacy => 'Politique de confidentialité';

  @override
  String get settingsTerms => 'Conditions d’utilisation';

  @override
  String get switchBusiness => 'Changer d’établissement';

  @override
  String get addBusiness => 'Ajouter un établissement';

  @override
  String get systemLanguage => 'Langue du téléphone';

  @override
  String get bookingEnabled => 'Accepter les réservations en ligne';

  @override
  String get autoConfirm =>
      'Confirmer automatiquement les réservations en ligne';

  @override
  String get autoConfirmHint =>
      'Désactivé : vous confirmez chaque demande vous-même.';

  @override
  String get slotInterval => 'Horaires de début toutes les';

  @override
  String get minNotice => 'Délai minimum';

  @override
  String get maxAdvance => 'Réservable jusqu’à';

  @override
  String get cancellationNotice =>
      'Annulation ou modification possible jusqu’à';

  @override
  String get maxActivePerCustomer => 'Rendez-vous à venir par client';

  @override
  String get bookingLinkSlug => 'Lien de réservation';

  @override
  String minutesValue(int n) {
    return '$n min';
  }

  @override
  String hoursValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n heures',
      one: '1 heure',
    );
    return '$_temp0';
  }

  @override
  String daysValue(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n jours',
      one: '1 jour',
    );
    return '$_temp0';
  }

  @override
  String inAdvance(String value) {
    return '$value à l’avance';
  }

  @override
  String beforeStart(String value) {
    return '$value avant';
  }

  @override
  String get remindersEnabled => 'Envoyer des rappels';

  @override
  String get remindersEnabledHint =>
      'Les clients reçoivent aussi une confirmation à la réservation, et un message si le rendez-vous change.';

  @override
  String get reminderTimes => 'Moments des rappels';

  @override
  String get addReminder => 'Ajouter un rappel';

  @override
  String get defaultChannel => 'Canal par défaut des nouveaux clients';

  @override
  String get addHours => 'Ajouter une plage';

  @override
  String get closedDay => 'Fermé';

  @override
  String get addClosure => 'Ajouter une fermeture';

  @override
  String get fromDate => 'Du';

  @override
  String get toDate => 'Au';

  @override
  String get reason => 'Motif (facultatif)';

  @override
  String get noClosures => 'Aucune fermeture prévue.';

  @override
  String get addService => 'Ajouter une prestation';

  @override
  String get editService => 'Modifier la prestation';

  @override
  String get serviceName => 'Nom de la prestation';

  @override
  String get duration => 'Durée';

  @override
  String get price => 'Prix';

  @override
  String get priceHint => '0 = non affiché';

  @override
  String get deposit => 'Acompte';

  @override
  String get bufferBefore => 'Préparation avant';

  @override
  String get bufferAfter => 'Battement après';

  @override
  String get servicePublic => 'Afficher sur la page de réservation';

  @override
  String get active => 'Actif';

  @override
  String get whoPerforms => 'Qui la réalise';

  @override
  String get removeService => 'Retirer la prestation';

  @override
  String get noServices => 'Pas encore de prestations.';

  @override
  String get addStaff => 'Ajouter un membre';

  @override
  String get editStaff => 'Modifier le membre';

  @override
  String get staffName => 'Nom';

  @override
  String get staffBookable => 'Les clients peuvent choisir cette personne';

  @override
  String get staffServices => 'Prestations';

  @override
  String get workingHours => 'Horaires de travail';

  @override
  String get workingHoursHint =>
      'Sans horaires personnels, cette personne suit les horaires d’ouverture.';

  @override
  String get usesOpeningHours => 'Suit les horaires d’ouverture';

  @override
  String get setPersonalHours => 'Définir des horaires personnels';

  @override
  String get breaks => 'Pauses';

  @override
  String get addBreak => 'Ajouter une pause';

  @override
  String get timeOff => 'Absences';

  @override
  String get addTimeOff => 'Ajouter une absence';

  @override
  String get noTimeOff => 'Aucune absence prévue.';

  @override
  String get appAccess => 'Accès à l’application';

  @override
  String get inviteToApp => 'Inviter dans l’application';

  @override
  String get inviteEmail => 'Son e-mail';

  @override
  String inviteSaved(String email) {
    return 'Invitation enregistrée. Demandez-lui de créer un compte avec $email.';
  }

  @override
  String invitePending(String email) {
    return 'Invité : $email';
  }

  @override
  String get hasAppAccess => 'A accès à l’application';

  @override
  String get roleOwner => 'Propriétaire';

  @override
  String get roleStaff => 'Équipe';

  @override
  String get removeStaff => 'Retirer de l’équipe';

  @override
  String removeStaffConfirm(String name) {
    return 'Retirer $name de l’équipe ? Ses rendez-vous passés sont conservés.';
  }

  @override
  String get plan => 'Formule';

  @override
  String get subTrialing => 'Essai gratuit';

  @override
  String get subActive => 'Actif';

  @override
  String get subPastDue => 'Paiement en retard';

  @override
  String get subCancelled => 'Résilié';

  @override
  String get subExpired => 'Expiré';

  @override
  String get trialEnds => 'Fin de l’essai';

  @override
  String get renewsOn => 'Renouvellement le';

  @override
  String get thisMonth => 'Ce mois-ci';

  @override
  String usageOf(int used, int max) {
    return '$used sur $max';
  }

  @override
  String get usageAppointments => 'Rendez-vous';

  @override
  String get usageMessages => 'Messages envoyés';

  @override
  String get usageStaff => 'Membres de l’équipe';

  @override
  String get unlimited => 'Illimité';

  @override
  String get contactToUpgrade => 'Pour changer de formule, contactez-nous.';

  @override
  String get yourName => 'Votre nom';

  @override
  String signedInAs(String email) {
    return 'Connecté en tant que $email';
  }

  @override
  String get aboutBody =>
      'Cette application aide les petits établissements à recevoir des réservations en ligne, envoyer des rappels par SMS, WhatsApp ou e-mail, et organiser leur journée.';

  @override
  String get helpBody =>
      'Une question ou un problème ? Contactez votre interlocuteur. Vos clients peuvent toujours gérer leur rendez-vous depuis le lien reçu dans leurs messages.';

  @override
  String get privacyBody =>
      'Nous conservons les informations de votre établissement ainsi que les noms, coordonnées et rendez-vous de vos clients uniquement pour fournir le service de réservation. Chaque établissement ne voit que ses propres données. Les clients peuvent demander à l’établissement de corriger ou supprimer leurs données.';

  @override
  String get termsBody =>
      'En utilisant cette application, vous vous engagez à l’utiliser légalement, à obtenir l’accord de vos clients avant de leur envoyer des messages et à protéger l’accès à votre compte.';
}
