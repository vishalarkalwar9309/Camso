/// Centralized multilingual localization dictionary for the CAMSO application.
/// Supports English ('en'), French ('fr'), German ('de'), and Italian ('it').
class AppStrings {
  static const List<String> supportedLanguages = ['en', 'fr', 'de', 'it'];

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      // Navigation
      'nav_home': 'Home',
      'nav_products': 'Products',
      'nav_search': 'Search',
      'nav_support': 'Support',
      'nav_profile': 'Profile',
      'nav_calculators': 'Calculators',

      // Headers
      'header_camso': 'CAMSO',
      'header_products': 'PRODUCTS',
      'header_search': 'SEARCH',
      'header_support': 'SUPPORT & RESOURCES',
      'header_profile': 'PROFILE',
      'header_find_dealer': 'FIND A DEALER',
      'header_share_feedback': 'SHARE FEEDBACK',
      'header_faq': 'FAQ',
      'header_bookmarks': 'BOOKMARKS',
      'header_product_updates': 'PRODUCT UPDATES',
      'header_notifications': 'NOTIFICATIONS',
      'header_language': 'LANGUAGE',
      'header_settings': 'SETTINGS',
      'header_about': 'ABOUT CAMSO',
      'header_legal': 'LEGAL & PRIVACY',
      'header_register': 'CREATE ACCOUNT',

      // Onboarding
      'onb_title_1': 'Built for the toughest jobs',
      'onb_desc_1':
          'Find the right tires and tracks for your compact construction equipment.',
      'onb_title_2': 'Product knowledge at your fingertips',
      'onb_desc_2':
          'Access product information, documents, technical support and customer stories.',
      'onb_title_3': 'Stay connected with CAMSO',
      'onb_desc_3':
          'Get product updates, support resources and dealer information in one place.',
      'onb_next': 'NEXT',
      'onb_get_started': 'GET STARTED',
      'onb_skip': 'Skip',

      // Home & Products
      'home_tagline': 'Your construction tire & track companion',
      'home_search_hint': 'Search products, PID or size',
      'home_product_categories': 'PRODUCT CATEGORIES',
      'home_see_all': 'See all',
      'home_cat_load_error': 'Failed to load categories. Tap to retry.',
      'home_feat_load_error': 'Unable to load featured products',
      'home_no_featured': 'No featured products currently available.',
      'home_retry': 'Retry',
      'prod_subtitle': 'Compact Construction Range',

      // Quick Actions
      'qa_find_dealer': 'Find a Dealer',
      'qa_support_library': 'Support Library',
      'qa_submit_feedback': 'Submit Feedback',
      'qa_my_bookmarks': 'My Bookmarks',

      // Section Titles
      'sec_quick_actions': 'QUICK ACTIONS',
      'sec_support_resources': 'SUPPORT & RESOURCES',
      'sec_featured_products': 'FEATURED PRODUCTS',
      'sec_popular_categories': 'POPULAR CATEGORIES',
      'sec_browse_products': 'BROWSE PRODUCTS',
      'sec_account_portal': 'ACCOUNT & PORTAL',
      'sec_system_settings': 'SYSTEM & SETTINGS',
      'sec_role_preview': 'ROLE PREVIEW SWITCHER',
      'sec_content_prefs': 'CONTENT & PREFERENCES',
      'sec_more': 'MORE',
      'sec_test_roles': 'TEST DIFFERENT APPLICATION ROLES',

      // Auth / Login / Registration
      'auth_badge': 'ROLE-BASED AUTH',
      'auth_sign_in_subtitle': 'Sign in to access role-specific resources',
      'auth_select_user_type': 'SELECT USER TYPE (DEMO PRESETS)',
      'auth_email_label': 'EMAIL ADDRESS',
      'auth_email_hint': 'user@company.com',
      'auth_password_label': 'PASSWORD',
      'auth_password_helper':
          'Enter password for {role}. For local testing without backend credentials, use Fast 1-Click Login below.',
      'auth_continue_guest': 'CONTINUE AS GUEST',
      'auth_sign_in_as': 'SIGN IN AS {role}',
      'auth_fast_login': 'Fast 1-Click Login as {role}',
      'auth_continue_guest_link': 'Continue as Guest without signing in',
      'auth_email_required': 'Please enter your email address.',
      'auth_email_invalid': 'Please enter a valid email address.',
      'auth_password_required': 'Please enter your password.',
      'auth_password_min': 'Password must be at least 8 characters.',
      'auth_confirm_password_label': 'CONFIRM PASSWORD',
      'auth_confirm_password_required': 'Please confirm your password.',
      'auth_password_mismatch': 'Passwords do not match.',
      'auth_display_name_label': 'FULL NAME (OPTIONAL)',
      'auth_display_name_hint': 'Your full name',
      'auth_display_name_max': 'Display name cannot exceed 100 characters.',
      'auth_sign_in_failed': 'Sign-in failed. Please verify credentials.',
      'auth_quick_login_failed': 'Quick login failed.',
      'auth_sign_in_success': 'Signed in successfully.',
      'auth_no_account': "Don't have an account?",
      'auth_create_account': 'CREATE ACCOUNT',
      'auth_create_account_title': 'End-User Registration',
      'auth_create_account_subtitle':
          'Create an account to sync bookmarks and submit feedback',
      'auth_register_btn': 'CREATE ACCOUNT',
      'auth_register_success': 'Account created and signed in.',
      'auth_register_failed': 'Registration failed. Please try again.',
      'auth_have_account': 'Already have an account?',
      'auth_end_user': 'End User',

      // Profile Menu & Account
      'prof_language': 'Language',
      'prof_bookmarks': 'My Bookmarks',
      'prof_saved_bookmarks': 'Saved Bookmarks',
      'prof_product_updates': 'Product Updates',
      'prof_notifications': 'Notifications',
      'prof_about': 'About CAMSO',
      'prof_about_ceat': 'About CAMSO by CEAT',
      'prof_contact': 'Contact & Help',
      'prof_contact_support': 'Contact Support',
      'prof_legal': 'Legal & Terms',
      'prof_legal_privacy': 'Legal & Privacy Notice',
      'prof_app_settings': 'App Settings',
      'prof_sign_out': 'Sign Out',
      'prof_sign_in': 'SIGN IN',
      'prof_guest_title': 'Browsing as Guest',
      'prof_guest_subtitle':
          'Sign in to access personalized dealer pricing, OEM manuals, and save bookmarks.',
      'prof_test_roles_hint':
          'Tap any role below for instant 1-click test login:',
      'prof_switch_role_hint':
          'Switch role view immediately to verify access rules:',
      'prof_switched_role': 'Switched to {role} mode.',
      'prof_bookmarks_stat': 'Bookmarks',
      'prof_unread_alerts': 'Unread Alerts',
      'prof_items_count': '{count} items',
      'prof_active': 'Active',
      'prof_unread_count': '{count} unread',
      'prof_edit_profile': 'Edit Profile',
      'prof_display_name': 'Display Name',
      'prof_email': 'Email',
      'prof_phone': 'Phone',
      'prof_organization': 'Organization',
      'prof_member_since': 'Member Since',
      'prof_edit_name_required': 'Display name cannot be empty.',
      'prof_edit_success': 'Profile updated successfully.',
      'prof_edit_failed': 'Unable to update profile.',
      'prof_refresh_error': 'Unable to refresh account details.',
      'prof_activity_title': 'Account Activity & Saved Calculations',
      'prof_activity_subtitle':
          'History, searches, and saved pressure calculations',
      'prof_logout_title': 'Log out of account?',
      'prof_logout_message':
          'You will return to a Guest session. Your local guest bookmarks will be preserved.',
      'prof_logout_confirm': 'Log Out',
      'prof_logout_progress': 'Signing out...',
      'prof_logout_success': 'Signed out. Now browsing as Guest.',
      'prof_logout_failed': 'Failed to sign out. Please try again.',
      'prof_end_user_role': 'End User',

      // Bookmarks & Sync
      'bm_tab_products': 'Products',
      'bm_tab_documents': 'Documents',
      'bm_tab_stories': 'Stories',
      'bm_filter_all': 'All',
      'bm_empty_products': 'No bookmarked products yet',
      'bm_empty_products_sub': 'Save products to find them quickly later.',
      'bm_empty_docs': 'No bookmarked documents yet',
      'bm_empty_docs_sub': 'Save documents to find them quickly later.',
      'bm_empty_stories': 'No bookmarked stories yet',
      'bm_empty_stories_sub': 'Save stories to find them quickly later.',
      'bm_browse_products': 'Browse Products',
      'bm_no_match': 'No matches in this category',
      'bm_no_match_sub': 'Try selecting "All" to see everything',
      'bm_added': 'Added to bookmarks',
      'bm_removed': 'Removed from bookmarks',
      'bm_syncing': 'Syncing saved bookmarks...',
      'bm_sync_success': 'Bookmarks synchronized ({count} items).',
      'bm_sync_failed':
          'Signed in, but bookmark sync failed. Local bookmarks are preserved.',
      'bm_guest_sync_banner':
          'Browsing as Guest. Sign in or create an account to sync bookmarks across devices.',

      // Settings & Preferences
      'set_notifications': 'NOTIFICATIONS',
      'set_product_updates': 'Product Updates',
      'set_product_updates_sub': 'New products and updates',
      'set_technical_bulletins': 'Technical Bulletins',
      'set_technical_bulletins_sub': 'Important safety notices',
      'set_promotions': 'Promotions',
      'set_promotions_sub': 'Fleet programs and offers',
      'set_dealer_alerts': 'Dealer Alerts',
      'set_dealer_alerts_sub': 'Nearby dealer events',
      'set_privacy': 'PRIVACY',
      'set_usage_analytics': 'Usage Analytics',
      'set_usage_analytics_sub': 'Help improve the app',
      'set_crash_reports': 'Crash Reports',
      'set_crash_reports_sub': 'Send crash data automatically',
      'set_application': 'APPLICATION',
      'set_terms': 'Terms of Use',
      'set_privacy_policy': 'Privacy Policy',
      'set_system_status': 'SYSTEM & CONNECTION STATUS',
      'set_offline_preview': 'No Internet / Offline Screen',
      'set_server_error_preview': 'Server Error Screen (503)',
      'set_general_error_preview': 'General Error Screen',
      'set_preview': 'Preview',
      'set_pref_saved': 'Preference saved.',
      'set_pref_save_failed': 'Unable to save preference.',
      'lang_more_soon': 'More languages coming soon.',
      'lang_changed_to': 'Language changed to {name}',
      'lang_sync_note': 'Language preference updated.',

      // Notifications & Legal & About
      'notif_mark_all_read': 'Mark all read',
      'notif_empty': 'No notifications yet',
      'legal_terms': 'Terms of Use',
      'legal_privacy': 'Privacy Policy',
      'legal_warranty': 'Warranty Disclaimer',
      'about_mission': 'OUR MISSION',

      // Common Buttons & Labels
      'btn_call': 'Call',
      'btn_email': 'Email',
      'btn_directions': 'Directions',
      'btn_submit': 'SUBMIT',
      'btn_search': 'Search',
      'btn_retry': 'TRY AGAIN',
      'btn_cancel': 'Cancel',
      'btn_save': 'SAVE',
      'btn_edit': 'Edit',
      'btn_close': 'Close',
      'btn_view_all': 'View All',
      'btn_reset_filter': 'Reset Filter',

      // Auth & Bookmarking Messages
      'msg_sign_in_required_bookmarks':
          'Please sign in to save and manage bookmarks.',
      'msg_sign_in_required_feedback': 'Sign in required to submit feedback.',
      'msg_no_dealers_found': 'No dealers found matching your search.',
      'msg_no_bookmarks': 'No bookmarks yet',
      'msg_no_bookmarks_desc':
          'Products and documents you bookmark will appear here.',
    },

    'fr': {
      // Navigation
      'nav_home': 'Accueil',
      'nav_products': 'Produits',
      'nav_search': 'Recherche',
      'nav_support': 'Support',
      'nav_profile': 'Profil',
      'nav_calculators': 'Calculateurs',

      // Headers
      'header_camso': 'CAMSO',
      'header_products': 'PRODUITS',
      'header_search': 'RECHERCHE',
      'header_support': 'SUPPORT ET RESSOURCES',
      'header_profile': 'PROFIL',
      'header_find_dealer': 'TROUVER UN CONCESSIONNAIRE',
      'header_share_feedback': 'DONNER VOTRE AVIS',
      'header_faq': 'FAQ',
      'header_bookmarks': 'MES FAVORIS',
      'header_product_updates': 'MISES À JOUR PRODUITS',
      'header_notifications': 'NOTIFICATIONS',
      'header_language': 'LANGUE',
      'header_settings': 'PARAMÈTRES',
      'header_about': 'À PROPOS DE CAMSO',
      'header_legal': 'MENTIONS LÉGALES',
      'header_register': 'CRÉER UN COMPTE',

      // Onboarding
      'onb_title_1': 'Conçus pour les travaux les plus exigeants',
      'onb_desc_1':
          'Trouvez les pneus et chenilles adaptés à vos équipements compacts de construction.',
      'onb_title_2': 'L’expertise produit à portée de main',
      'onb_desc_2':
          'Accédez aux fiches produits, documents, support technique et témoignages clients.',
      'onb_title_3': 'Restez connecté avec CAMSO',
      'onb_desc_3':
          'Recevez les nouveautés produits, ressources de support et infos concessionnaires.',
      'onb_next': 'SUIVANT',
      'onb_get_started': 'COMMENCER',
      'onb_skip': 'Passer',

      // Home & Products
      'home_tagline': 'Votre partenaire pneus et chenilles de construction',
      'home_search_hint': 'Rechercher produits, PID ou dimension',
      'home_product_categories': 'CATÉGORIES DE PRODUITS',
      'home_see_all': 'Tout voir',
      'home_cat_load_error':
          'Échec du chargement des catégories. Appuyez pour réessayer.',
      'home_feat_load_error': 'Impossible de charger les produits vedettes',
      'home_no_featured': 'Aucun produit vedette disponible pour le moment.',
      'home_retry': 'Réessayer',
      'prod_subtitle': 'Gamme Construction Compacte',

      // Quick Actions
      'qa_find_dealer': 'Concessionnaires',
      'qa_support_library': 'Bibliothèque Support',
      'qa_submit_feedback': 'Donner un avis',
      'qa_my_bookmarks': 'Mes favoris',

      // Section Titles
      'sec_quick_actions': 'ACTIONS RAPIDES',
      'sec_support_resources': 'SUPPORT ET RESSOURCES',
      'sec_featured_products': 'PRODUITS EN VEDETTE',
      'sec_popular_categories': 'CATÉGORIES POPULAIRES',
      'sec_browse_products': 'PARCOURIR LES PRODUITS',
      'sec_account_portal': 'COMPTE ET PORTAIL',
      'sec_system_settings': 'SYSTÈME ET PARAMÈTRES',
      'sec_role_preview': 'SÉLECTEUR DE RÔLE DÉMO',
      'sec_content_prefs': 'CONTENU ET PRÉFÉRENCES',
      'sec_more': 'PLUS',
      'sec_test_roles': 'TESTER DIFFÉRENTS RÔLES',

      // Auth / Login / Registration
      'auth_badge': 'AUTHENTIFICATION',
      'auth_sign_in_subtitle':
          'Connectez-vous pour accéder aux ressources dédiées',
      'auth_select_user_type': 'TYPE D’UTILISATEUR (PRÉRÉGLAGES DÉMO)',
      'auth_email_label': 'ADRESSE E-MAIL',
      'auth_email_hint': 'utilisateur@entreprise.com',
      'auth_password_label': 'MOT DE PASSE',
      'auth_password_helper':
          'Saisissez le mot de passe pour {role}. Pour les tests locaux, utilisez la connexion rapide ci-dessous.',
      'auth_continue_guest': 'CONTINUER EN INVITÉ',
      'auth_sign_in_as': 'SE CONNECTER ({role})',
      'auth_fast_login': 'Connexion rapide ({role})',
      'auth_continue_guest_link': 'Continuer en tant qu’invité sans connexion',
      'auth_email_required': 'Veuillez saisir votre adresse e-mail.',
      'auth_email_invalid': 'Veuillez saisir une adresse e-mail valide.',
      'auth_password_required': 'Veuillez saisir votre mot de passe.',
      'auth_password_min':
          'Le mot de passe doit contenir au moins 8 caractères.',
      'auth_confirm_password_label': 'CONFIRMER LE MOT DE PASSE',
      'auth_confirm_password_required':
          'Veuillez confirmer votre mot de passe.',
      'auth_password_mismatch': 'Les mots de passe ne correspondent pas.',
      'auth_display_name_label': 'NOM COMPLET (OPTIONNEL)',
      'auth_display_name_hint': 'Votre nom complet',
      'auth_display_name_max':
          'Le nom affiché ne peut pas dépasser 100 caractères.',
      'auth_sign_in_failed':
          'Échec de la connexion. Vérifiez vos identifiants.',
      'auth_quick_login_failed': 'Échec de la connexion rapide.',
      'auth_sign_in_success': 'Connexion réussie.',
      'auth_no_account': 'Vous n’avez pas de compte ?',
      'auth_create_account': 'CRÉER UN COMPTE',
      'auth_create_account_title': 'Inscription Utilisateur',
      'auth_create_account_subtitle':
          'Créez un compte pour synchroniser vos favoris et envoyer votre avis',
      'auth_register_btn': 'CRÉER UN COMPTE',
      'auth_register_success': 'Compte créé et connecté.',
      'auth_register_failed': 'Échec de l’inscription. Veuillez réessayer.',
      'auth_have_account': 'Vous avez déjà un compte ?',
      'auth_end_user': 'Utilisateur',

      // Profile Menu & Account
      'prof_language': 'Langue',
      'prof_bookmarks': 'Mes favoris',
      'prof_saved_bookmarks': 'Favoris enregistrés',
      'prof_product_updates': 'Mises à jour produits',
      'prof_notifications': 'Notifications',
      'prof_about': 'À propos de CAMSO',
      'prof_about_ceat': 'À propos de CAMSO par CEAT',
      'prof_contact': 'Contact et assistance',
      'prof_contact_support': 'Contacter le support',
      'prof_legal': 'Mentions légales',
      'prof_legal_privacy': 'Mentions légales et confidentialité',
      'prof_app_settings': 'Paramètres de l’application',
      'prof_sign_out': 'Se déconnecter',
      'prof_sign_in': 'SE CONNECTER',
      'prof_guest_title': 'Navigation en invité',
      'prof_guest_subtitle':
          'Connectez-vous pour voir les prix concessionnaires, guides OEM et sauvegarder vos favoris.',
      'prof_test_roles_hint':
          'Appuyez sur un rôle pour une connexion test en 1 clic :',
      'prof_switch_role_hint':
          'Changez de rôle immédiatement pour vérifier les permissions :',
      'prof_switched_role': 'Mode {role} activé.',
      'prof_bookmarks_stat': 'Favoris',
      'prof_unread_alerts': 'Alertes non lues',
      'prof_items_count': '{count} éléments',
      'prof_active': 'Actif',
      'prof_unread_count': '{count} non lues',
      'prof_edit_profile': 'Modifier le profil',
      'prof_display_name': 'Nom affiché',
      'prof_email': 'E-mail',
      'prof_phone': 'Téléphone',
      'prof_organization': 'Organisation',
      'prof_member_since': 'Membre depuis',
      'prof_edit_name_required': 'Le nom affiché ne peut pas être vide.',
      'prof_edit_success': 'Profil mis à jour avec succès.',
      'prof_edit_failed': 'Impossible de mettre à jour le profil.',
      'prof_refresh_error': 'Impossible d’actualiser les données du profil.',
      'prof_activity_title': 'Activité et calculs enregistrés',
      'prof_activity_subtitle':
          'Historique, recherches et calculs de pression sauvegardés',
      'prof_logout_title': 'Se déconnecter du compte ?',
      'prof_logout_message':
          'Vous reviendrez en session invité. Vos favoris locaux d’invité seront conservés.',
      'prof_logout_confirm': 'Se déconnecter',
      'prof_logout_progress': 'Déconnexion...',
      'prof_logout_success': 'Déconnecté. Navigation en tant qu’invité.',
      'prof_logout_failed': 'Échec de la déconnexion. Veuillez réessayer.',
      'prof_end_user_role': 'Utilisateur',

      // Bookmarks & Sync
      'bm_tab_products': 'Produits',
      'bm_tab_documents': 'Documents',
      'bm_tab_stories': 'Témoignages',
      'bm_filter_all': 'Tous',
      'bm_empty_products': 'Aucun produit favori pour le moment',
      'bm_empty_products_sub':
          'Enregistrez des produits pour les retrouver rapidement.',
      'bm_empty_docs': 'Aucun document favori pour le moment',
      'bm_empty_docs_sub':
          'Enregistrez des documents pour les retrouver rapidement.',
      'bm_empty_stories': 'Aucun témoignage favori pour le moment',
      'bm_empty_stories_sub':
          'Enregistrez des témoignages pour les retrouver rapidement.',
      'bm_browse_products': 'Parcourir les produits',
      'bm_no_match': 'Aucun résultat dans cette catégorie',
      'bm_no_match_sub': 'Sélectionnez « Tous » pour tout afficher',
      'bm_added': 'Ajouté aux favoris',
      'bm_removed': 'Retiré des favoris',
      'bm_syncing': 'Synchronisation des favoris...',
      'bm_sync_success': 'Favoris synchronisés ({count} éléments).',
      'bm_sync_failed':
          'Connecté, mais la synchronisation des favoris a échoué. Vos favoris locaux sont conservés.',
      'bm_guest_sync_banner':
          'Navigation en invité. Connectez-vous ou créez un compte pour synchroniser vos favoris.',

      // Settings & Preferences
      'set_notifications': 'NOTIFICATIONS',
      'set_product_updates': 'Mises à jour produits',
      'set_product_updates_sub': 'Nouveaux produits et mises à jour',
      'set_technical_bulletins': 'Bulletins techniques',
      'set_technical_bulletins_sub': 'Avis de sécurité importants',
      'set_promotions': 'Promotions',
      'set_promotions_sub': 'Programmes flotte et offres',
      'set_dealer_alerts': 'Alertes concessionnaires',
      'set_dealer_alerts_sub': 'Événements concessionnaires à proximité',
      'set_privacy': 'CONFIDENTIALITÉ',
      'set_usage_analytics': 'Statistiques d’utilisation',
      'set_usage_analytics_sub': 'Aider à améliorer l’application',
      'set_crash_reports': 'Rapports d’erreurs',
      'set_crash_reports_sub': 'Envoyer automatiquement les rapports',
      'set_application': 'APPLICATION',
      'set_terms': 'Conditions d’utilisation',
      'set_privacy_policy': 'Politique de confidentialité',
      'set_system_status': 'ÉTAT DU SYSTÈME ET CONNEXION',
      'set_offline_preview': 'Écran Hors ligne / Sans Internet',
      'set_server_error_preview': 'Écran Erreur Serveur (503)',
      'set_general_error_preview': 'Écran Erreur Générale',
      'set_preview': 'Aperçu',
      'set_pref_saved': 'Préférence enregistrée.',
      'set_pref_save_failed': 'Impossible d’enregistrer la préférence.',
      'lang_more_soon': 'Autres langues bientôt disponibles.',
      'lang_changed_to': 'Langue changée en {name}',
      'lang_sync_note': 'Préférence de langue mise à jour.',

      // Notifications & Legal & About
      'notif_mark_all_read': 'Tout marquer lu',
      'notif_empty': 'Aucune notification pour le moment',
      'legal_terms': 'Conditions d’utilisation',
      'legal_privacy': 'Politique de confidentialité',
      'legal_warranty': 'Clause de garantie',
      'about_mission': 'NOTRE MISSION',

      // Common Buttons & Labels
      'btn_call': 'Appeler',
      'btn_email': 'E-mail',
      'btn_directions': 'Itinéraire',
      'btn_submit': 'ENVOYER',
      'btn_search': 'Rechercher',
      'btn_retry': 'RÉESSAYER',
      'btn_cancel': 'Annuler',
      'btn_save': 'ENREGISTRER',
      'btn_edit': 'Modifier',
      'btn_close': 'Fermer',
      'btn_view_all': 'Voir tout',
      'btn_reset_filter': 'Réinitialiser le filtre',

      // Auth & Bookmarking Messages
      'msg_sign_in_required_bookmarks':
          'Connexion requise pour sauvegarder des favoris.',
      'msg_sign_in_required_feedback':
          'Connexion requise pour donner un avis.',
      'msg_no_dealers_found': 'Aucun concessionnaire trouvé.',
      'msg_no_bookmarks': 'Aucun favori pour le moment',
      'msg_no_bookmarks_desc':
          'Les produits et documents enregistrés apparaîtront ici.',
    },

    'de': {
      // Navigation
      'nav_home': 'Startseite',
      'nav_products': 'Produkte',
      'nav_search': 'Suche',
      'nav_support': 'Support',
      'nav_profile': 'Profil',
      'nav_calculators': 'Rechner',

      // Headers
      'header_camso': 'CAMSO',
      'header_products': 'PRODUKTE',
      'header_search': 'SUCHE',
      'header_support': 'SUPPORT & RESSOURCEN',
      'header_profile': 'PROFIL',
      'header_find_dealer': 'HÄNDLER FINDEN',
      'header_share_feedback': 'FEEDBACK GEBEN',
      'header_faq': 'FAQ',
      'header_bookmarks': 'MEINE LESEZEICHEN',
      'header_product_updates': 'PRODUKT-UPDATES',
      'header_notifications': 'BENACHRICHTIGUNGEN',
      'header_language': 'SPRACHE',
      'header_settings': 'EINSTELLUNGEN',
      'header_about': 'ÜBER CAMSO',
      'header_legal': 'RECHTLICHES & DATENSCHUTZ',
      'header_register': 'KONTO ERSTELLEN',

      // Onboarding
      'onb_title_1': 'Gebaut für härteste Einsätze',
      'onb_desc_1':
          'Finden Sie die passenden Reifen und Ketten für Ihre kompakten Baumaschinen.',
      'onb_title_2': 'Produktwissen jederzeit griffbereit',
      'onb_desc_2':
          'Greifen Sie auf Produktdaten, Dokumente, technischen Support und Kundenberichte zu.',
      'onb_title_3': 'Verbunden bleiben mit CAMSO',
      'onb_desc_3':
          'Erhalten Sie Produkt-Updates, Support-Ressourcen und Händlerinfos an einem Ort.',
      'onb_next': 'WEITER',
      'onb_get_started': 'LOSLEGEN',
      'onb_skip': 'Überspringen',

      // Home & Products
      'home_tagline': 'Ihr Begleiter für Baumaschinenreifen & -ketten',
      'home_search_hint': 'Produkte, PID oder Größe suchen',
      'home_product_categories': 'PRODUKTKATEGORIEN',
      'home_see_all': 'Alle ansehen',
      'home_cat_load_error':
          'Kategorien konnten nicht geladen werden. Tippen zum Wiederholen.',
      'home_feat_load_error':
          'Empfohlene Produkte konnten nicht geladen werden',
      'home_no_featured': 'Derzeit keine empfohlenen Produkte verfügbar.',
      'home_retry': 'Erneut versuchen',
      'prod_subtitle': 'Kompaktbaumaschinen-Sortiment',

      // Quick Actions
      'qa_find_dealer': 'Händler finden',
      'qa_support_library': 'Support-Bibliothek',
      'qa_submit_feedback': 'Feedback geben',
      'qa_my_bookmarks': 'Meine Lesezeichen',

      // Section Titles
      'sec_quick_actions': 'SCHNELLZUGRIFF',
      'sec_support_resources': 'SUPPORT & RESSOURCEN',
      'sec_featured_products': 'EMPFOHLENE PRODUKTE',
      'sec_popular_categories': 'BELIEBTE KATEGORIEN',
      'sec_browse_products': 'PRODUKTE DURCHSUCHEN',
      'sec_account_portal': 'KONTO & PORTAL',
      'sec_system_settings': 'SYSTEM & EINSTELLUNGEN',
      'sec_role_preview': 'ROLLENVORSCHAU-WECHSLER',
      'sec_content_prefs': 'INHALTE & EINSTELLUNGEN',
      'sec_more': 'MEHR',
      'sec_test_roles': 'VERSCHIEDENE ROLLEN TESTEN',

      // Auth / Login / Registration
      'auth_badge': 'ROLLENBASIERTER LOGIN',
      'auth_sign_in_subtitle':
          'Melden Sie sich für rollenspezifische Ressourcen an',
      'auth_select_user_type': 'BENUTZERTYP WÄHLEN (DEMO-VORGABEN)',
      'auth_email_label': 'E-MAIL-ADRESSE',
      'auth_email_hint': 'benutzer@firma.de',
      'auth_password_label': 'PASSWORT',
      'auth_password_helper':
          'Passwort für {role} eingeben. Für lokale Tests ohne Zugangsdaten unten die 1-Klick-Anmeldung nutzen.',
      'auth_continue_guest': 'ALS GAST FORTFAHREN',
      'auth_sign_in_as': 'ANMELDEN ALS {role}',
      'auth_fast_login': '1-Klick-Anmeldung als {role}',
      'auth_continue_guest_link': 'Ohne Anmeldung als Gast fortfahren',
      'auth_email_required': 'Bitte geben Sie Ihre E-Mail-Adresse ein.',
      'auth_email_invalid': 'Bitte geben Sie eine gültige E-Mail-Adresse ein.',
      'auth_password_required': 'Bitte geben Sie Ihr Passwort ein.',
      'auth_password_min':
          'Das Passwort muss mindestens 8 Zeichen lang sein.',
      'auth_confirm_password_label': 'PASSWORT BESTÄTIGEN',
      'auth_confirm_password_required':
          'Bitte bestätigen Sie Ihr Passwort.',
      'auth_password_mismatch': 'Passwörter stimmen nicht überein.',
      'auth_display_name_label': 'VOLLSTÄNDIGER NAME (OPTIONAL)',
      'auth_display_name_hint': 'Ihr vollständiger Name',
      'auth_display_name_max':
          'Der Anzeigename darf maximal 100 Zeichen lang sein.',
      'auth_sign_in_failed':
          'Anmeldung fehlgeschlagen. Bitte Zugangsdaten prüfen.',
      'auth_quick_login_failed': 'Schnellanmeldung fehlgeschlagen.',
      'auth_sign_in_success': 'Erfolgreich angemeldet.',
      'auth_no_account': 'Noch kein Konto?',
      'auth_create_account': 'KONTO ERSTELLEN',
      'auth_create_account_title': 'Benutzerregistrierung',
      'auth_create_account_subtitle':
          'Erstellen Sie ein Konto zum Synchronisieren von Lesezeichen und Feedback',
      'auth_register_btn': 'KONTO ERSTELLEN',
      'auth_register_success': 'Konto erstellt und angemeldet.',
      'auth_register_failed':
          'Registrierung fehlgeschlagen. Bitte erneut versuchen.',
      'auth_have_account': 'Bereits ein Konto vorhanden?',
      'auth_end_user': 'Endkunde',

      // Profile Menu & Account
      'prof_language': 'Sprache',
      'prof_bookmarks': 'Meine Lesezeichen',
      'prof_saved_bookmarks': 'Gespeicherte Lesezeichen',
      'prof_product_updates': 'Produkt-Updates',
      'prof_notifications': 'Benachrichtigungen',
      'prof_about': 'Über CAMSO',
      'prof_about_ceat': 'Über CAMSO by CEAT',
      'prof_contact': 'Kontakt & Hilfe',
      'prof_contact_support': 'Support kontaktieren',
      'prof_legal': 'Rechtliches & Bedingungen',
      'prof_legal_privacy': 'Rechtliches & Datenschutzhinweis',
      'prof_app_settings': 'App-Einstellungen',
      'prof_sign_out': 'Abmelden',
      'prof_sign_in': 'ANMELDEN',
      'prof_guest_title': 'Als Gast surfen',
      'prof_guest_subtitle':
          'Melden Sie sich an für Händlerpreise, OEM-Handbücher und Lesezeichen.',
      'prof_test_roles_hint':
          'Tippen Sie für eine 1-Klick-Testanmeldung auf eine Rolle:',
      'prof_switch_role_hint':
          'Rollenansicht direkt wechseln, um Zugriffsrechte zu prüfen:',
      'prof_switched_role': 'Zu {role}-Modus gewechselt.',
      'prof_bookmarks_stat': 'Lesezeichen',
      'prof_unread_alerts': 'Ungelesen',
      'prof_items_count': '{count} Einträge',
      'prof_active': 'Aktiv',
      'prof_unread_count': '{count} ungelesen',
      'prof_edit_profile': 'Profil bearbeiten',
      'prof_display_name': 'Anzeigename',
      'prof_email': 'E-Mail',
      'prof_phone': 'Telefon',
      'prof_organization': 'Organisation',
      'prof_member_since': 'Mitglied seit',
      'prof_edit_name_required': 'Anzeigename darf nicht leer sein.',
      'prof_edit_success': 'Profil erfolgreich aktualisiert.',
      'prof_edit_failed': 'Profil konnte nicht aktualisiert werden.',
      'prof_refresh_error':
          'Kontodaten konnten nicht aktualisiert werden.',
      'prof_activity_title': 'Kontoaktivität & gespeicherte Berechnungen',
      'prof_activity_subtitle':
          'Verlauf, Suchen und gespeicherte Druckberechnungen',
      'prof_logout_title': 'Vom Konto abmelden?',
      'prof_logout_message':
          'Sie kehren zur Gast-Sitzung zurück. Lokale Gast-Lesezeichen bleiben erhalten.',
      'prof_logout_confirm': 'Abmelden',
      'prof_logout_progress': 'Abmeldung läuft...',
      'prof_logout_success': 'Abgemeldet. Sie surfen jetzt als Gast.',
      'prof_logout_failed':
          'Abmeldung fehlgeschlagen. Bitte erneut versuchen.',
      'prof_end_user_role': 'Endkunde',

      // Bookmarks & Sync
      'bm_tab_products': 'Produkte',
      'bm_tab_documents': 'Dokumente',
      'bm_tab_stories': 'Berichte',
      'bm_filter_all': 'Alle',
      'bm_empty_products': 'Noch keine Produkte gespeichert',
      'bm_empty_products_sub':
          'Speichern Sie Produkte für den schnellen Zugriff.',
      'bm_empty_docs': 'Noch keine Dokumente gespeichert',
      'bm_empty_docs_sub':
          'Speichern Sie Dokumente für den schnellen Zugriff.',
      'bm_empty_stories': 'Noch keine Berichte gespeichert',
      'bm_empty_stories_sub':
          'Speichern Sie Berichte für den schnellen Zugriff.',
      'bm_browse_products': 'Produkte durchsuchen',
      'bm_no_match': 'Keine Treffer in dieser Kategorie',
      'bm_no_match_sub': 'Wählen Sie „Alle“, um alles anzuzeigen',
      'bm_added': 'Zu Lesezeichen hinzugefügt',
      'bm_removed': 'Aus Lesezeichen entfernt',
      'bm_syncing': 'Lesezeichen werden synchronisiert...',
      'bm_sync_success': 'Lesezeichen synchronisiert ({count} Einträge).',
      'bm_sync_failed':
          'Angemeldet, aber Lesezeichen-Synchronisierung fehlgeschlagen. Lokale Lesezeichen bleiben erhalten.',
      'bm_guest_sync_banner':
          'Gastmodus aktiv. Melden Sie sich an oder registrieren Sie sich, um Lesezeichen geräteübergreifend zu synchronisieren.',

      // Settings & Preferences
      'set_notifications': 'BENACHRICHTIGUNGEN',
      'set_product_updates': 'Produkt-Updates',
      'set_product_updates_sub': 'Neue Produkte und Updates',
      'set_technical_bulletins': 'Technische Hinweise',
      'set_technical_bulletins_sub': 'Wichtige Sicherheitshinweise',
      'set_promotions': 'Aktionen',
      'set_promotions_sub': 'Flottenprogramme und Angebote',
      'set_dealer_alerts': 'Händler-Hinweise',
      'set_dealer_alerts_sub': 'Veranstaltungen bei Händlern in der Nähe',
      'set_privacy': 'DATENSCHUTZ',
      'set_usage_analytics': 'Nutzungsanalyse',
      'set_usage_analytics_sub': 'Zur Verbesserung der App beitragen',
      'set_crash_reports': 'Absturzberichte',
      'set_crash_reports_sub': 'Absturzdaten automatisch senden',
      'set_application': 'ANWENDUNG',
      'set_terms': 'Nutzungsbedingungen',
      'set_privacy_policy': 'Datenschutzerklärung',
      'set_system_status': 'SYSTEM & VERBINDUNGSSTATUS',
      'set_offline_preview': 'Offline- / Kein-Internet-Ansicht',
      'set_server_error_preview': 'Serverfehler-Ansicht (503)',
      'set_general_error_preview': 'Allgemeine Fehleransicht',
      'set_preview': 'Vorschau',
      'set_pref_saved': 'Einstellung gespeichert.',
      'set_pref_save_failed': 'Einstellung konnte nicht gespeichert werden.',
      'lang_more_soon': 'Weitere Sprachen folgen in Kürze.',
      'lang_changed_to': 'Sprache geändert zu {name}',
      'lang_sync_note': 'Spracheinstellung aktualisiert.',

      // Notifications & Legal & About
      'notif_mark_all_read': 'Alle gelesen',
      'notif_empty': 'Noch keine Benachrichtigungen',
      'legal_terms': 'Nutzungsbedingungen',
      'legal_privacy': 'Datenschutzerklärung',
      'legal_warranty': 'Garantiehinweis',
      'about_mission': 'UNSERE MISSION',

      // Common Buttons & Labels
      'btn_call': 'Anrufen',
      'btn_email': 'E-Mail',
      'btn_directions': 'Route',
      'btn_submit': 'ABSENDEN',
      'btn_search': 'Suchen',
      'btn_retry': 'ERNEUT VERSUCHEN',
      'btn_cancel': 'Abbrechen',
      'btn_save': 'SPEICHERN',
      'btn_edit': 'Bearbeiten',
      'btn_close': 'Schließen',
      'btn_view_all': 'Alle ansehen',
      'btn_reset_filter': 'Filter zurücksetzen',

      // Auth & Bookmarking Messages
      'msg_sign_in_required_bookmarks':
          'Anmeldung erforderlich, um Lesezeichen zu speichern.',
      'msg_sign_in_required_feedback': 'Anmeldung erforderlich für Feedback.',
      'msg_no_dealers_found': 'Keine Händler gefunden.',
      'msg_no_bookmarks': 'Noch keine Lesezeichen',
      'msg_no_bookmarks_desc':
          'Gespeicherte Produkte und Dokumente werden hier angezeigt.',
    },

    'it': {
      // Navigation
      'nav_home': 'Home',
      'nav_products': 'Prodotti',
      'nav_search': 'Cerca',
      'nav_support': 'Supporto',
      'nav_profile': 'Profilo',
      'nav_calculators': 'Calcolatori',

      // Headers
      'header_camso': 'CAMSO',
      'header_products': 'PRODOTTI',
      'header_search': 'CERCA',
      'header_support': 'SUPPORTO & RISORSE',
      'header_profile': 'PROFILO',
      'header_find_dealer': 'TROVA UN RIVENDITORE',
      'header_share_feedback': 'INVIA FEEDBACK',
      'header_faq': 'FAQ',
      'header_bookmarks': 'I MIEI PREFERITI',
      'header_product_updates': 'AGGIORNAMENTI PRODOTTO',
      'header_notifications': 'NOTIFICHE',
      'header_language': 'LINGUA',
      'header_settings': 'IMPOSTAZIONI',
      'header_about': 'INFORMAZIONI SU CAMSO',
      'header_legal': 'NOTE LEGALI & PRIVACY',
      'header_register': 'CREA ACCOUNT',

      // Onboarding
      'onb_title_1': 'Progettati per i lavori più duri',
      'onb_desc_1':
          'Trova gli pneumatici e i cingoli giusti per le tue macchine compatte.',
      'onb_title_2': 'Informazioni di prodotto sempre con te',
      'onb_desc_2':
          'Accedi a schede prodotto, documenti, supporto tecnico e storie dei clienti.',
      'onb_title_3': 'Resta connesso con CAMSO',
      'onb_desc_3':
          'Ricevi aggiornamenti prodotto, risorse di supporto e info rivenditori.',
      'onb_next': 'AVANTI',
      'onb_get_started': 'INIZIA',
      'onb_skip': 'Salta',

      // Home & Products
      'home_tagline': 'Il tuo compagno per pneumatici e cingoli edili',
      'home_search_hint': 'Cerca prodotti, PID o misura',
      'home_product_categories': 'CATEGORIE PRODOTTO',
      'home_see_all': 'Vedi tutti',
      'home_cat_load_error':
          'Impossibile caricare le categorie. Tocca per riprovare.',
      'home_feat_load_error': 'Impossibile caricare i prodotti in evidenza',
      'home_no_featured': 'Nessun prodotto in evidenza disponibile.',
      'home_retry': 'Riprova',
      'prod_subtitle': 'Gamma Costruzioni Compatte',

      // Quick Actions
      'qa_find_dealer': 'Trova Rivenditore',
      'qa_support_library': 'Libreria Supporto',
      'qa_submit_feedback': 'Invia Feedback',
      'qa_my_bookmarks': 'I Miei Preferiti',

      // Section Titles
      'sec_quick_actions': 'AZIONI RAPIDE',
      'sec_support_resources': 'SUPPORTO & RISORSE',
      'sec_featured_products': 'PRODOTTI IN EVIDENZA',
      'sec_popular_categories': 'CATEGORIE POPOLARI',
      'sec_browse_products': 'SFOGLIA PRODOTTI',
      'sec_account_portal': 'ACCOUNT & PORTALE',
      'sec_system_settings': 'SISTEMA & IMPOSTAZIONI',
      'sec_role_preview': 'SELETTORE RUOLO DEMO',
      'sec_content_prefs': 'CONTENUTI & PREFERENZE',
      'sec_more': 'ALTRO',
      'sec_test_roles': 'PROVA DIVERSI RUOLI APPLICATIVI',

      // Auth / Login / Registration
      'auth_badge': 'ACCESSO PER RUOLO',
      'auth_sign_in_subtitle': 'Accedi per risorse dedicate al tuo ruolo',
      'auth_select_user_type': 'SELEZIONA TIPO UTENTE (PRESET DEMO)',
      'auth_email_label': 'INDIRIZZO EMAIL',
      'auth_email_hint': 'utente@azienda.com',
      'auth_password_label': 'PASSWORD',
      'auth_password_helper':
          'Inserisci la password per {role}. Per test locali usa il login rapido qui sotto.',
      'auth_continue_guest': 'CONTINUA COME OSPITE',
      'auth_sign_in_as': 'ACCEDI COME {role}',
      'auth_fast_login': 'Accesso rapido come {role}',
      'auth_continue_guest_link': 'Continua come Ospite senza accedere',
      'auth_email_required': 'Inserisci il tuo indirizzo email.',
      'auth_email_invalid': 'Inserisci un indirizzo email valido.',
      'auth_password_required': 'Inserisci la tua password.',
      'auth_password_min': 'La password deve contenere almeno 8 caratteri.',
      'auth_confirm_password_label': 'CONFERMA PASSWORD',
      'auth_confirm_password_required': 'Conferma la tua password.',
      'auth_password_mismatch': 'Le password non corrispondono.',
      'auth_display_name_label': 'NOME COMPLETO (OPZIONALE)',
      'auth_display_name_hint': 'Il tuo nome completo',
      'auth_display_name_max':
          'Il nome visualizzato non può superare 100 caratteri.',
      'auth_sign_in_failed': 'Accesso non riuscito. Verifica le credenziali.',
      'auth_quick_login_failed': 'Accesso rapido non riuscito.',
      'auth_sign_in_success': 'Accesso effettuato con successo.',
      'auth_no_account': 'Non hai un account?',
      'auth_create_account': 'CREA ACCOUNT',
      'auth_create_account_title': 'Registrazione Utente',
      'auth_create_account_subtitle':
          'Crea un account per sincronizzare preferiti e inviare feedback',
      'auth_register_btn': 'CREA ACCOUNT',
      'auth_register_success': 'Account creato e accesso effettuato.',
      'auth_register_failed': 'Registrazione non riuscita. Riprova.',
      'auth_have_account': 'Hai già un account?',
      'auth_end_user': 'Utente Finale',

      // Profile Menu & Account
      'prof_language': 'Lingua',
      'prof_bookmarks': 'I miei preferiti',
      'prof_saved_bookmarks': 'Preferiti salvati',
      'prof_product_updates': 'Aggiornamenti prodotto',
      'prof_notifications': 'Notifiche',
      'prof_about': 'Informazioni su CAMSO',
      'prof_about_ceat': 'Informazioni su CAMSO by CEAT',
      'prof_contact': 'Contatti & Assistenza',
      'prof_contact_support': 'Contatta il supporto',
      'prof_legal': 'Note legali & Termini',
      'prof_legal_privacy': 'Note legali & Privacy',
      'prof_app_settings': 'Impostazioni app',
      'prof_sign_out': 'Disconnetti',
      'prof_sign_in': 'ACCEDI',
      'prof_guest_title': 'Navigazione come Ospite',
      'prof_guest_subtitle':
          'Accedi per vedere i prezzi rivenditori, manuali OEM e salvare preferiti.',
      'prof_test_roles_hint':
          'Tocca un ruolo per l’accesso test in 1 clic:',
      'prof_switch_role_hint':
          'Cambia vista ruolo immediatamente per verificare gli accessi:',
      'prof_switched_role': 'Modalità {role} attivata.',
      'prof_bookmarks_stat': 'Preferiti',
      'prof_unread_alerts': 'Avvisi non letti',
      'prof_items_count': '{count} elementi',
      'prof_active': 'Attivo',
      'prof_unread_count': '{count} non letti',
      'prof_edit_profile': 'Modifica Profilo',
      'prof_display_name': 'Nome visualizzato',
      'prof_email': 'Email',
      'prof_phone': 'Telefono',
      'prof_organization': 'Organizzazione',
      'prof_member_since': 'Membro dal',
      'prof_edit_name_required': 'Il nome visualizzato non può essere vuoto.',
      'prof_edit_success': 'Profilo aggiornato con successo.',
      'prof_edit_failed': 'Impossibile aggiornare il profilo.',
      'prof_refresh_error': 'Impossibile aggiornare i dettagli dell’account.',
      'prof_activity_title': 'Attività Account e Calcoli Salvati',
      'prof_activity_subtitle':
          'Cronologia, ricerche e calcoli di pressione salvati',
      'prof_logout_title': 'Disconnettersi dall’account?',
      'prof_logout_message':
          'Tornerai alla sessione Ospite. I preferiti locali ospite saranno conservati.',
      'prof_logout_confirm': 'Disconnetti',
      'prof_logout_progress': 'Disconnessione...',
      'prof_logout_success': 'Disconnesso. Navigazione come Ospite.',
      'prof_logout_failed': 'Disconnessione non riuscita. Riprova.',
      'prof_end_user_role': 'Utente Finale',

      // Bookmarks & Sync
      'bm_tab_products': 'Prodotti',
      'bm_tab_documents': 'Documenti',
      'bm_tab_stories': 'Storie',
      'bm_filter_all': 'Tutti',
      'bm_empty_products': 'Nessun prodotto nei preferiti',
      'bm_empty_products_sub':
          'Salva i prodotti per ritrovarli velocemente.',
      'bm_empty_docs': 'Nessun documento nei preferiti',
      'bm_empty_docs_sub': 'Salva i documenti per ritrovarli velocemente.',
      'bm_empty_stories': 'Nessuna storia nei preferiti',
      'bm_empty_stories_sub': 'Salva le storie per ritrovarle velocemente.',
      'bm_browse_products': 'Sfoglia Prodotti',
      'bm_no_match': 'Nessun risultato in questa categoria',
      'bm_no_match_sub': 'Seleziona "Tutti" per vedere tutto',
      'bm_added': 'Aggiunto ai preferiti',
      'bm_removed': 'Rimosso dai preferiti',
      'bm_syncing': 'Sincronizzazione preferiti...',
      'bm_sync_success': 'Preferiti sincronizzati ({count} elementi).',
      'bm_sync_failed':
          'Accesso riuscito, ma sincronizzazione preferiti non riuscita. I preferiti locali sono conservati.',
      'bm_guest_sync_banner':
          'Navigazione come Ospite. Accedi o crea un account per sincronizzare i preferiti tra dispositivi.',

      // Settings & Preferences
      'set_notifications': 'NOTIFICHE',
      'set_product_updates': 'Aggiornamenti Prodotto',
      'set_product_updates_sub': 'Nuovi prodotti e aggiornamenti',
      'set_technical_bulletins': 'Bollettini Tecnici',
      'set_technical_bulletins_sub': 'Avvisi importanti sulla sicurezza',
      'set_promotions': 'Promozioni',
      'set_promotions_sub': 'Programmi flotta e offerte',
      'set_dealer_alerts': 'Avvisi Rivenditori',
      'set_dealer_alerts_sub': 'Eventi rivenditori nelle vicinanze',
      'set_privacy': 'PRIVACY',
      'set_usage_analytics': 'Analisi Utilizzo',
      'set_usage_analytics_sub': 'Aiuta a migliorare l’app',
      'set_crash_reports': 'Segnalazioni Crash',
      'set_crash_reports_sub': 'Invia automaticamente i dati di errore',
      'set_application': 'APPLICAZIONE',
      'set_terms': 'Termini di Utilizzo',
      'set_privacy_policy': 'Informativa sulla Privacy',
      'set_system_status': 'STATO SISTEMA E CONNESSIONE',
      'set_offline_preview': 'Schermata Offline / Nessuna Rete',
      'set_server_error_preview': 'Schermata Errore Server (503)',
      'set_general_error_preview': 'Schermata Errore Generale',
      'set_preview': 'Anteprima',
      'set_pref_saved': 'Preferenza salvata.',
      'set_pref_save_failed': 'Impossibile salvare la preferenza.',
      'lang_more_soon': 'Altre lingue in arrivo.',
      'lang_changed_to': 'Lingua cambiata in {name}',
      'lang_sync_note': 'Preferenza lingua aggiornata.',

      // Notifications & Legal & About
      'notif_mark_all_read': 'Segna tutto letto',
      'notif_empty': 'Nessuna notifica',
      'legal_terms': 'Termini di Utilizzo',
      'legal_privacy': 'Informativa sulla Privacy',
      'legal_warranty': 'Esclusione di Garanzia',
      'about_mission': 'LA NOSTRA MISSIONE',

      // Common Buttons & Labels
      'btn_call': 'Chiama',
      'btn_email': 'Email',
      'btn_directions': 'Indicazioni',
      'btn_submit': 'INVIA',
      'btn_search': 'Cerca',
      'btn_retry': 'RIPROVA',
      'btn_cancel': 'Annulla',
      'btn_save': 'SALVA',
      'btn_edit': 'Modifica',
      'btn_close': 'Chiudi',
      'btn_view_all': 'Vedi tutti',
      'btn_reset_filter': 'Reimposta filtro',

      // Auth & Bookmarking Messages
      'msg_sign_in_required_bookmarks':
          'Accesso richiesto per salvare i preferiti.',
      'msg_sign_in_required_feedback':
          'Accesso richiesto per inviare feedback.',
      'msg_no_dealers_found': 'Nessun rivenditore trovato.',
      'msg_no_bookmarks': 'Nessun preferito salvato',
      'msg_no_bookmarks_desc':
          'I prodotti e documenti salvati appariranno qui.',
    },
  };

  static const Map<String, List<String>> _monthsShort = {
    'en': [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ],
    'fr': [
      'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
      'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
    ],
    'de': [
      'Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun',
      'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez',
    ],
    'it': [
      'gen', 'feb', 'mar', 'apr', 'mag', 'giu',
      'lug', 'ago', 'set', 'ott', 'nov', 'dic',
    ],
  };

  /// Retrieve localized string for [key] with fallback to English.
  static String tr(String key, [String language = 'en']) {
    final langMap = _localizedValues[language] ?? _localizedValues['en']!;
    return langMap[key] ?? _localizedValues['en']?[key] ?? key;
  }

  /// Retrieve localized string and substitute `{param}` placeholders.
  static String trFormat(
    String key,
    Map<String, String> params, [
    String language = 'en',
  ]) {
    var result = tr(key, language);
    params.forEach((k, v) {
      result = result.replaceAll('{$k}', v);
    });
    return result;
  }

  /// Locale-aware short date formatter supporting EN, FR, DE, and IT.
  static String formatDate(DateTime date, [String language = 'en']) {
    final months = _monthsShort[language] ?? _monthsShort['en']!;
    final m = months[date.month - 1];
    final d = date.day;
    final y = date.year;
    switch (language) {
      case 'fr':
      case 'it':
        return '$d $m $y';
      case 'de':
        return '$d. $m $y';
      case 'en':
      default:
        return '$m $d, $y';
    }
  }

  /// Parse an ISO-8601 date string and return localized display formatting,
  /// returning the original string untouched if unparseable.
  static String formatDateString(String rawDate, [String language = 'en']) {
    final trimmed = rawDate.trim();
    if (trimmed.isEmpty) return rawDate;
    final parsed = DateTime.tryParse(trimmed);
    if (parsed == null) return rawDate;
    return formatDate(parsed, language);
  }
}
