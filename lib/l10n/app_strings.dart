import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

class AppStrings {
  AppStrings(this.locale);

  final Locale locale;

  static const supportedLocales = [Locale('es'), Locale('en')];

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    _AppStringsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  static AppStrings of(BuildContext context) {
    final strings = Localizations.of<AppStrings>(context, AppStrings);
    assert(strings != null, 'AppStrings not found in context');
    return strings!;
  }

  bool get isSpanish => locale.languageCode != 'en';
  String get dateLocale => isSpanish ? 'es' : 'en';

  String get appTitle => 'Puzless';
  String get defaultUsername => isSpanish ? 'Jugador' : 'Player';

  String get navGames => isSpanish ? 'Juegos' : 'Games';
  String get navProfile => isSpanish ? 'Perfil' : 'Profile';
  String get navSettings => isSpanish ? 'Ajustes' : 'Settings';

  String homeGreeting(String username) =>
      isSpanish ? '¡Hola, $username!' : 'Hi, $username!';
  String get homeChallengePrompt =>
      isSpanish ? '¿Listo para un desafío?' : 'Ready for a challenge?';
  String levelShort(int level) => isSpanish ? 'Nv. $level' : 'Lv. $level';
  String get progress => isSpanish ? 'Progreso' : 'Progress';
  String get played => isSpanish ? 'Jugados' : 'Played';
  String get won => isSpanish ? 'Ganados' : 'Won';
  String get streak => isSpanish ? 'Racha' : 'Streak';
  String get dailyChallenge => isSpanish ? 'Desafío Diario' : 'Daily Challenge';
  String get dailyChallengeCta => isSpanish
      ? '¡Completa el reto de hoy y gana XP extra!'
      : 'Complete today\'s challenge and earn extra XP!';
  String get games => isSpanish ? 'Juegos' : 'Games';

  String get profileLevelLabel => isSpanish ? 'Nivel' : 'Level';
  String get totalExperience =>
      isSpanish ? 'Experiencia Total' : 'Total Experience';
  String nextLevel(int level) =>
      isSpanish ? 'Siguiente nivel: Nv. $level' : 'Next level: Lv. $level';
  String get matchesPlayed => isSpanish ? 'Partidas' : 'Matches';
  String get victories => isSpanish ? 'Victorias' : 'Wins';
  String get currentStreak => isSpanish ? 'Racha actual' : 'Current streak';
  String get bestStreak => isSpanish ? 'Mejor racha' : 'Best streak';
  String get winRate => isSpanish ? 'Tasa de victoria' : 'Win rate';
  String get coins => isSpanish ? 'Monedas' : 'Coins';
  String get shop => isSpanish ? 'Tienda' : 'Shop';
  String get shopSubtitle => isSpanish
      ? 'Gasta tus monedas en avatares y fondos'
      : 'Spend your coins on avatars and backgrounds';
  String get avatars => isSpanish ? 'Avatares' : 'Avatars';
  String get backgrounds => isSpanish ? 'Fondos' : 'Backgrounds';
  String get general => isSpanish ? 'General' : 'General';
  String get inherited => isSpanish ? 'Heredado' : 'Inherited';
  String get useGeneralBackground =>
      isSpanish ? 'Usar fondo general' : 'Use general background';
  String get forScreen => isSpanish ? 'Para la pantalla' : 'For screen';
  String get buy => isSpanish ? 'Comprar' : 'Buy';
  String get equip => isSpanish ? 'Equipar' : 'Equip';
  String get equipped => isSpanish ? 'Equipado' : 'Equipped';
  String get owned => isSpanish ? 'Adquirido' : 'Owned';
  String get notEnoughCoins =>
      isSpanish ? 'No tienes suficientes monedas' : 'Not enough coins';
  String avatarPurchased(String name) =>
      isSpanish ? '¡$name desbloqueado!' : '$name unlocked!';
  String avatarName(String id) {
    switch (id) {
      case 'avatar_default':
        return isSpanish ? 'Clásico' : 'Classic';
      case 'avatar_rocket':
        return isSpanish ? 'Cohete' : 'Rocket';
      case 'avatar_star':
        return isSpanish ? 'Estrella' : 'Star';
      case 'avatar_flame':
        return isSpanish ? 'Llama' : 'Flame';
      case 'avatar_palette':
        return isSpanish ? 'Artista' : 'Artist';
      case 'avatar_martial':
        return isSpanish ? 'Guerrero' : 'Warrior';
      case 'avatar_crown':
        return isSpanish ? 'Corona' : 'Crown';
      case 'avatar_diamond':
        return isSpanish ? 'Diamante' : 'Diamond';
      default:
        return id;
    }
  }

  String lockedUntilLevel(int level) => isSpanish
      ? 'Se desbloquea en el nivel $level'
      : 'Unlocks at level $level';
  String get locked => isSpanish ? 'Bloqueado' : 'Locked';
  String backgroundName(String id) {
    switch (id) {
      case 'bg_default':
        return isSpanish ? 'Clásico' : 'Classic';
      case 'bg_sunset':
        return isSpanish ? 'Atardecer' : 'Sunset';
      case 'bg_ocean':
        return isSpanish ? 'Océano' : 'Ocean';
      case 'bg_forest':
        return isSpanish ? 'Bosque' : 'Forest';
      case 'bg_midnight':
        return isSpanish ? 'Medianoche' : 'Midnight';
      case 'bg_neon':
        return isSpanish ? 'Neón' : 'Neon';
      case 'bg_galaxy':
        return isSpanish ? 'Galaxia' : 'Galaxy';
      default:
        return id;
    }
  }

  String get changeName => isSpanish ? 'Cambiar nombre' : 'Change name';
  String get yourName => isSpanish ? 'Tu nombre' : 'Your name';
  String get cancel => isSpanish ? 'Cancelar' : 'Cancel';
  String get save => isSpanish ? 'Guardar' : 'Save';

  String get account => isSpanish ? 'Cuenta' : 'Account';
  String get signIn => isSpanish ? 'Entrar' : 'Sign in';
  String get signUp => isSpanish ? 'Crear cuenta' : 'Create account';
  String get signOut => isSpanish ? 'Cerrar sesión' : 'Sign out';
  String get email => isSpanish ? 'Correo' : 'Email';
  String get password => isSpanish ? 'Contraseña' : 'Password';
  String get alreadyHaveAccount =>
      isSpanish ? 'Ya tengo cuenta' : 'I already have an account';
  String get needAccount => isSpanish ? 'Soy nuevo' : 'I\'m new';
  String get saveProgressTitle =>
      isSpanish ? 'Guarda tu progreso' : 'Save your progress';
  String get saveProgressBody => isSpanish
      ? 'Crea una cuenta para no perder nivel, monedas ni medallas al cambiar de teléfono.'
      : 'Create an account so your level, coins, and medals follow you to a new phone.';
  String get confirmEmail => isSpanish
      ? 'Revisa tu correo para confirmar la cuenta y luego entra.'
      : 'Check your email to confirm the account, then sign in.';
  String get invalidCredentials => isSpanish
      ? 'Correo o contraseña incorrectos.'
      : 'Incorrect email or password.';
  String get emailInUse => isSpanish
      ? 'Ese correo ya está registrado.'
      : 'That email is already registered.';
  String get weakPassword => isSpanish
      ? 'La contraseña debe tener al menos 6 caracteres.'
      : 'Password must be at least 6 characters.';
  String get invalidEmail =>
      isSpanish ? 'Escribe un correo válido.' : 'Enter a valid email.';
  String get authGenericError => isSpanish
      ? 'No se pudo conectar. Inténtalo de nuevo.'
      : 'Could not connect. Try again.';
  String get signOutConfirm => isSpanish
      ? '¿Cerrar sesión en este teléfono?'
      : 'Sign out on this phone?';
  String authErrorMessage(String code) {
    switch (code) {
      case 'invalid_credentials':
        return invalidCredentials;
      case 'email_in_use':
        return emailInUse;
      case 'weak_password':
        return weakPassword;
      case 'confirm_email':
        return confirmEmail;
      default:
        return authGenericError;
    }
  }

  String get medals => isSpanish ? 'Medallero' : 'Medals';
  String get yourMedals => isSpanish ? 'Tus medallas' : 'Your medals';
  String get ranking => isSpanish ? 'Ranking' : 'Ranking';
  String get gold => isSpanish ? 'Oro' : 'Gold';
  String get silver => isSpanish ? 'Plata' : 'Silver';
  String get bronze => isSpanish ? 'Bronce' : 'Bronze';
  String get signInToRank => isSpanish
      ? 'Entra con tu cuenta para ver el ranking.'
      : 'Sign in to see the ranking.';
  String get cloudRankingHint => isSpanish
      ? 'El ranking global aparece cuando la nube está conectada.'
      : 'The global ranking appears once the cloud is connected.';
  String get rankingEmpty => isSpanish
      ? 'Todavía no hay jugadores en el medallero.'
      : 'No players on the medal table yet.';
  String get couldNotLoadRanking => isSpanish
      ? 'No se pudo cargar el ranking.'
      : 'Could not load the ranking.';
  String get retry => isSpanish ? 'Reintentar' : 'Retry';

  String medalTitle(String id) {
    switch (id) {
      case 'wins_1':
        return isSpanish ? 'Primera victoria' : 'First win';
      case 'wins_25':
        return isSpanish ? 'Veinte y cinco' : 'Twenty-five';
      case 'wins_100':
        return isSpanish ? 'Centenario' : 'Centurion';
      case 'streak_3':
        return isSpanish ? 'En racha' : 'On a roll';
      case 'streak_7':
        return isSpanish ? 'Semana imparable' : 'Unstoppable week';
      case 'streak_30':
        return isSpanish ? 'Imparable' : 'Unstoppable';
      case 'level_5':
        return isSpanish ? 'Aprendiz' : 'Apprentice';
      case 'level_11':
        return isSpanish ? 'Maestría' : 'Mastery';
      case 'daily_1':
        return isSpanish ? 'Reto del día' : 'Daily dare';
      case 'daily_7':
        return isSpanish ? 'Semana de retos' : 'Challenge week';
      case 'daily_30':
        return isSpanish ? 'Hábito' : 'Habit';
      case 'collection_all':
        return isSpanish ? 'Colección' : 'Collection';
      default:
        return id;
    }
  }

  String medalHow(String id) {
    switch (id) {
      case 'wins_1':
        return isSpanish ? 'Gana 1 partida' : 'Win 1 game';
      case 'wins_25':
        return isSpanish ? 'Gana 25 partidas' : 'Win 25 games';
      case 'wins_100':
        return isSpanish ? 'Gana 100 partidas' : 'Win 100 games';
      case 'streak_3':
        return isSpanish ? 'Gana 3 seguidas' : 'Win 3 in a row';
      case 'streak_7':
        return isSpanish ? 'Gana 7 seguidas' : 'Win 7 in a row';
      case 'streak_30':
        return isSpanish ? 'Gana 30 seguidas' : 'Win 30 in a row';
      case 'level_5':
        return isSpanish ? 'Llega al nivel 5' : 'Reach level 5';
      case 'level_11':
        return isSpanish ? 'Llega al nivel 11' : 'Reach level 11';
      case 'daily_1':
        return isSpanish
            ? 'Completa 1 desafío diario'
            : 'Complete 1 daily challenge';
      case 'daily_7':
        return isSpanish
            ? 'Completa 7 desafíos diarios'
            : 'Complete 7 daily challenges';
      case 'daily_30':
        return isSpanish
            ? 'Completa 30 desafíos diarios'
            : 'Complete 30 daily challenges';
      case 'collection_all':
        return isSpanish
            ? 'Gana al menos una vez en cada juego'
            : 'Win every game at least once';
      default:
        return id;
    }
  }

  String medalMetal(String metal) {
    switch (metal) {
      case 'gold':
        return gold;
      case 'silver':
        return silver;
      case 'bronze':
        return bronze;
      default:
        return metal;
    }
  }

  String get settings => isSpanish ? 'Ajustes' : 'Settings';
  String get appearance => isSpanish ? 'Apariencia' : 'Appearance';
  String get darkMode => isSpanish ? 'Modo oscuro' : 'Dark mode';
  String get on => isSpanish ? 'Activado' : 'On';
  String get off => isSpanish ? 'Desactivado' : 'Off';
  String get soundAndVibration =>
      isSpanish ? 'Sonido y vibración' : 'Sound and haptics';
  String get sounds => isSpanish ? 'Sonidos' : 'Sounds';
  String get music => isSpanish ? 'Música' : 'Music';
  String get vibration => isSpanish ? 'Vibración' : 'Haptics';
  String get language => isSpanish ? 'Idioma' : 'Language';
  String get useSystemLanguage =>
      isSpanish ? 'Usar idioma del sistema' : 'Use system language';
  String get developerNotes =>
      isSpanish ? 'Notas del desarrollador' : 'Developer notes';
  String get about => isSpanish ? 'Acerca de' : 'About';
  String get version => isSpanish ? 'Versión' : 'Version';
  String get madeForCuriousMinds => isSpanish
      ? 'Hecho con amor para mentes curiosas'
      : 'Made with love for curious minds';

  String get creatorTitle => isSpanish ? 'CREADOR' : 'CREATOR';
  String get creatorFooter => isSpanish
      ? 'Esta experiencia fue imaginada, diseñada y construida por Edwin Ledezma by ElezDev.'
      : 'This experience was imagined, designed, and built by Edwin Ledezma by ElezDev.';
  String get developerSignature => 'EDWIN LEDEZMA BY ELEZDEV';
  String get developerCardTitle => isSpanish
      ? 'Esta app fue imaginada, diseñada y construida por Edwin Ledezma.'
      : 'This app was imagined, designed, and built by Edwin Ledezma.';
  String get developerCardBody => isSpanish
      ? 'Puzlessapp es un ritual de neón, lógica e intuición creado para mentes curiosas por ElezDev.'
      : 'Puzlessapp is a neon ritual of logic and intuition crafted for curious minds by ElezDev.';
  String get developerBadgeDesign =>
      isSpanish ? 'Diseño original' : 'Original design';
  String get developerBadgeBuild => 'Build by ElezDev';
  String get developerBadgeEnergy =>
      isSpanish ? 'Energía puzzle neón' : 'Neon puzzle energy';

  String get systemDefault => isSpanish ? 'Sistema' : 'System';
  String get spanish => isSpanish ? 'Español' : 'Spanish';
  String get english => 'English';
  String languageLabel(String code) {
    switch (code) {
      case 'es':
        return spanish;
      case 'en':
        return english;
      default:
        return systemDefault;
    }
  }

  String get dailyDifficultyLabel => isSpanish ? 'Dificultad' : 'Difficulty';
  String get challengeCompleted =>
      isSpanish ? '¡Desafío completado!' : 'Challenge completed!';
  String challengeScore(int score) =>
      isSpanish ? 'Puntuación: $score' : 'Score: $score';
  String get playAgain => isSpanish ? 'Jugar de nuevo' : 'Play again';
  String get playNow => isSpanish ? '¡Jugar ahora!' : 'Play now!';

  String get congratulations =>
      isSpanish ? '¡Felicidades!' : 'Congratulations!';
  String get keepTrying => isSpanish ? '¡Sigue intentando!' : 'Keep trying!';
  String completedGame(String gameTitle) =>
      isSpanish ? 'Has completado $gameTitle' : 'You completed $gameTitle';
  String get dontGiveUp => isSpanish
      ? 'No te rindas, puedes hacerlo'
      : 'Don\'t give up, you can do it';
  String get points => isSpanish ? 'Puntos' : 'Points';
  String get time => isSpanish ? 'Tiempo' : 'Time';
  String get home => isSpanish ? 'Inicio' : 'Home';
  String get play => isSpanish ? 'Jugar' : 'Play';

  String get versusAi => isSpanish ? 'vs IA' : 'vs AI';
  String get versusPlayer => isSpanish ? 'vs Jugador' : 'vs Player';
  String turnOf(String player) =>
      isSpanish ? 'Turno de $player' : '$player\'s turn';
  String winnerText(String winner) =>
      isSpanish ? '¡$winner gana!' : '$winner wins!';
  String get draw => isSpanish ? '¡Empate!' : 'Draw!';
  String get newMatch => isSpanish ? 'Nueva partida' : 'New match';
  String ticTacToeGameTitle({bool draw = false}) {
    final game = gameName('tic_tac_toe');
    return draw ? '$game - ${isSpanish ? 'Empate' : 'Draw'}' : game;
  }

  String movesCount(int moves) =>
      isSpanish ? '$moves movimientos' : '$moves moves';
  String pairsProgress(int found, int total) => '$found / $total';
  String get restart => isSpanish ? 'Reiniciar' : 'Restart';

  String roundLabel(int round) => isSpanish ? 'Ronda $round' : 'Round $round';
  String pointsShort(int score) => isSpanish ? '$score pts' : '$score pts';
  String get cardNoRecord => isSpanish ? 'Aún sin récord' : 'No record yet';
  String cardRecord(int score, int wins) {
    if (isSpanish) {
      final victories = wins == 1 ? '1 victoria' : '$wins victorias';
      return 'Récord $score · $victories';
    }
    final victories = wins == 1 ? '1 win' : '$wins wins';
    return 'Best $score · $victories';
  }

  String get watchSequence =>
      isSpanish ? 'Observa la secuencia...' : 'Watch the sequence...';
  String get repeatSequence => isSpanish
      ? 'Tu turno - repite la secuencia'
      : 'Your turn - repeat the sequence';
  String patternGameTitle(int round) =>
      '${gameName('pattern')} - ${roundLabel(round)}';

  String errorsLabel(int errors, int maxErrors) =>
      isSpanish ? 'Errores: $errors/$maxErrors' : 'Errors: $errors/$maxErrors';
  String get erase => isSpanish ? 'Borrar' : 'Erase';
  String get newGame => isSpanish ? 'Nuevo' : 'New';

  String colorMatchInstruction() => isSpanish
      ? '¿De qué COLOR está escrita la palabra?'
      : 'What COLOR is the word written in?';
  String colorMatchGameTitle(int round) =>
      '${gameName('color_match')} - ${roundLabel(round)}';

  String goalLabel(int value) => isSpanish ? 'Meta: $value' : 'Goal: $value';
  String bestTileLabel(int value) =>
      isSpanish ? 'Mejor: $value' : 'Best: $value';
  String get game2048Hint => isSpanish
      ? 'Desliza para unir números iguales'
      : 'Swipe to merge equal numbers';
  String minesLabel(int remaining) =>
      isSpanish ? 'Minas: $remaining' : 'Mines: $remaining';
  String get minesweeperHint => isSpanish
      ? 'Toca para revelar, mantén pulsado para marcar'
      : 'Tap to reveal, long-press to flag';

  String attemptsLeft(int attempts) =>
      isSpanish ? 'Intentos: $attempts' : 'Tries: $attempts';
  String get pickLetter => isSpanish ? 'Elige una letra' : 'Pick a letter';
  String get hangmanHint => isSpanish
      ? 'Adivina la palabra letra a letra'
      : 'Guess the word letter by letter';
  String wordWas(String word) =>
      isSpanish ? 'La palabra era: $word' : 'The word was: $word';
  String get hintLabel => isSpanish ? 'Pista' : 'Hint';
  String get showHint => isSpanish ? 'Ver pista' : 'Show hint';

  String hangmanCategory(String key) {
    switch (key) {
      case 'animal':
        return isSpanish ? 'Animal' : 'Animal';
      case 'objeto':
        return isSpanish ? 'Objeto' : 'Object';
      case 'lugar':
        return isSpanish ? 'Lugar' : 'Place';
      case 'naturaleza':
        return isSpanish ? 'Naturaleza' : 'Nature';
      case 'comida':
        return isSpanish ? 'Comida' : 'Food';
      case 'color':
        return isSpanish ? 'Color' : 'Color';
      default:
        return '';
    }
  }

  String difficultyLabel(String value) {
    switch (value) {
      case 'Fácil':
        return isSpanish ? 'Fácil' : 'Easy';
      case 'Medio':
        return isSpanish ? 'Medio' : 'Medium';
      case 'Difícil':
        return isSpanish ? 'Difícil' : 'Hard';
      default:
        return value;
    }
  }

  String colorName(String value) {
    switch (value) {
      case 'Rojo':
        return isSpanish ? 'Rojo' : 'Red';
      case 'Azul':
        return isSpanish ? 'Azul' : 'Blue';
      case 'Verde':
        return isSpanish ? 'Verde' : 'Green';
      case 'Amarillo':
        return isSpanish ? 'Amarillo' : 'Yellow';
      case 'Morado':
        return isSpanish ? 'Morado' : 'Purple';
      case 'Naranja':
        return isSpanish ? 'Naranja' : 'Orange';
      case 'Rosa':
        return isSpanish ? 'Rosa' : 'Pink';
      case 'Cian':
        return isSpanish ? 'Cian' : 'Cyan';
      default:
        return value;
    }
  }

  // ── Lives / chests / boosters ──
  String get livesTitle => isSpanish ? 'Vidas' : 'Lives';
  String get outOfLives => isSpanish ? '¡Sin vidas!' : 'Out of lives!';
  String get livesFull => isSpanish ? 'llenas' : 'full';
  String get livesFullLong => isSpanish
      ? 'Tienes todas tus vidas. ¡A jugar!'
      : 'Your lives are full. Go play!';
  String nextLifeIn(String time) =>
      isSpanish ? 'Próxima vida en $time' : 'Next life in $time';
  String refillLives(int price) =>
      isSpanish ? 'Recargar vidas · $price' : 'Refill lives · $price';
  String get close => isSpanish ? 'Cerrar' : 'Close';
  String get lifeCostHint => isSpanish
      ? 'Cada intento usa 1 vida. Si superas el nivel, la recuperas.'
      : 'Each attempt uses 1 life. Clear the level to get it back.';
  String get boosters => isSpanish ? 'Potenciadores' : 'Boosters';
  String get chestTitle => isSpanish ? 'Cofres de estrellas' : 'Star chests';
  String chapterStarsProgress(int stars, int total) => '$stars/$total ★';
  String get claim => isSpanish ? 'Abrir' : 'Open';
  String get claimed => isSpanish ? 'Abierto' : 'Opened';
  String starsNeeded(int n) => isSpanish ? '$n ★' : '$n ★';
  String coinsReward(int n) => '+$n';
  String get chestOpened => isSpanish ? '¡Cofre abierto!' : 'Chest opened!';
  String get awesome => isSpanish ? '¡Genial!' : 'Awesome!';
  String boughtBooster(String name) =>
      isSpanish ? '$name comprado' : '$name purchased';

  // ── Level path ──
  String levelNumber(int n) => isSpanish ? 'Nivel $n' : 'Level $n';
  String get levelPath => isSpanish ? 'Camino de niveles' : 'Level path';
  String get freePlay => isSpanish ? 'Juego libre' : 'Free play';
  String get playLevel => isSpanish ? '¡Jugar!' : 'Play!';
  String get goNextLevel => isSpanish ? 'Siguiente nivel' : 'Next level';
  String get levelLocked => isSpanish
      ? 'Supera el nivel anterior para desbloquearlo'
      : 'Beat the previous level to unlock it';
  String get levelFailed => isSpanish ? 'Nivel no superado' : 'Level failed';
  String get levelCleared => isSpanish ? '¡Nivel superado!' : 'Level cleared!';
  String get newRecordStars =>
      isSpanish ? '¡Nuevo récord de estrellas!' : 'New star record!';
  String get bossLevel => isSpanish ? 'Nivel jefe' : 'Boss level';
  String chapterLabel(int n) => isSpanish ? 'Capítulo $n' : 'Chapter $n';
  String starsGoal(int two, int three) => isSpanish
      ? '★★ $two pts  ·  ★★★ $three pts'
      : '★★ $two pts  ·  ★★★ $three pts';
  String levelsDone(int done, int total) =>
      isSpanish ? '$done/$total niveles' : '$done/$total levels';
  String get featured => isSpanish ? 'Destacados' : 'Featured';
  String get allGames => isSpanish ? 'Todos los juegos' : 'All games';
  String get continueLabel => isSpanish ? 'Continuar' : 'Continue';
  String get winToPass =>
      isSpanish ? 'Gana para superar el nivel' : 'Win to clear the level';
  String targetPoints(int n) => isSpanish ? 'Meta: $n pts' : 'Goal: $n pts';
  String get movesLabel => isSpanish ? 'Movimientos' : 'Moves';
  String get tapToStart => isSpanish ? 'Toca para empezar' : 'Tap to start';
  String get tapToDrop =>
      isSpanish ? 'Toca para soltar el bloque' : 'Tap to drop the block';
  String get swipeToMove =>
      isSpanish ? 'Desliza para moverte' : 'Swipe to move';
  String get dragToFly => isSpanish ? 'Arrastra para pilotar' : 'Drag to fly';
  String get perfect => isSpanish ? '¡PERFECTO!' : 'PERFECT!';
  String get shuffle => isSpanish ? 'Mezclando…' : 'Shuffling…';
  String get hopHint => isSpanish
      ? 'Toca para saltar · desliza para girar'
      : 'Tap to hop · swipe to turn';
  String get bossIncoming => isSpanish ? '¡JEFE EN CAMINO!' : 'BOSS INCOMING!';

  String gameName(String id) {
    switch (id) {
      case 'hop':
        return isSpanish ? 'Salto Urbano' : 'City Hop';
      case 'gems':
        return isSpanish ? 'Joyas Neón' : 'Neon Gems';
      case 'space':
        return isSpanish ? 'Galaxia' : 'Galaxy';
      case 'snake':
        return isSpanish ? 'Serpiente Neón' : 'Neon Snake';
      case 'stack':
        return isSpanish ? 'Torre' : 'Tower';
      case 'tic_tac_toe':
        return isSpanish ? 'Triqui' : 'Tic-Tac-Toe';
      case 'memory':
        return isSpanish ? 'Memoria' : 'Memory';
      case 'slide_puzzle':
        return isSpanish ? 'Deslizar' : 'Slide Puzzle';
      case 'pattern':
        return isSpanish ? 'Patrones' : 'Patterns';
      case 'sudoku':
        return 'Sudoku';
      case 'color_match':
        return 'Color Match';
      case '2048':
        return '2048';
      case 'minesweeper':
        return isSpanish ? 'Buscaminas' : 'Minesweeper';
      case 'breakout':
        return 'Breakout';
      case 'hangman':
        return isSpanish ? 'Adivina la palabra' : 'Guess the Word';
      case 'tetris':
        return 'Tetris';
      default:
        return id;
    }
  }

  String gameDescription(String id) {
    switch (id) {
      case 'hop':
        return isSpanish
            ? 'Cruza calles, ríos y vías hasta la meta'
            : 'Cross roads, rivers and rails to the finish';
      case 'gems':
        return isSpanish
            ? 'Combina 3 o más gemas y desata combos'
            : 'Match 3+ gems and unleash combos';
      case 'space':
        return isSpanish
            ? 'Pilota tu nave y destruye oleadas enemigas'
            : 'Fly your ship and blast enemy waves';
      case 'snake':
        return isSpanish
            ? 'Come, crece y esquiva los muros'
            : 'Eat, grow and dodge the walls';
      case 'stack':
        return isSpanish
            ? 'Apila bloques perfectos hasta el cielo'
            : 'Stack perfect blocks up to the sky';
      case 'tic_tac_toe':
        return isSpanish
            ? 'El clásico tres en raya'
            : 'The classic three-in-a-row';
      case 'memory':
        return isSpanish
            ? 'Encuentra los pares ocultos'
            : 'Find the hidden pairs';
      case 'slide_puzzle':
        return isSpanish
            ? 'Ordena las piezas deslizando'
            : 'Arrange the tiles by sliding';
      case 'pattern':
        return isSpanish
            ? 'Repite la secuencia de colores'
            : 'Repeat the color sequence';
      case 'sudoku':
        return isSpanish
            ? 'Completa la cuadrícula numérica'
            : 'Complete the number grid';
      case 'color_match':
        return isSpanish
            ? 'Acierta el color correcto'
            : 'Pick the correct color';
      case '2048':
        return isSpanish
            ? 'Une los números y llega a 2048'
            : 'Merge numbers and reach 2048';
      case 'minesweeper':
        return isSpanish
            ? 'Despeja el campo sin pisar minas'
            : 'Clear the field without mines';
      case 'breakout':
        return isSpanish
            ? 'Rompe los bloques, la pelota acelera'
            : 'Break the blocks, the ball speeds up';
      case 'hangman':
        return isSpanish
            ? 'Adivina la palabra letra a letra'
            : 'Guess the word letter by letter';
      case 'tetris':
        return isSpanish
            ? 'Completa líneas mientras todo cae más rápido'
            : 'Clear lines as the pieces fall faster';
      default:
        return id;
    }
  }

  String gameCategory(String id) {
    switch (id) {
      case 'hop':
      case 'gems':
      case 'space':
      case 'snake':
      case 'stack':
        return 'Arcade Pro';
      case 'tic_tac_toe':
        return isSpanish ? 'Clásicos' : 'Classics';
      case 'memory':
      case 'pattern':
        return isSpanish ? 'Memoria' : 'Memory';
      case 'slide_puzzle':
      case 'sudoku':
        return isSpanish ? 'Lógica' : 'Logic';
      case 'color_match':
        return isSpanish ? 'Reflejos' : 'Reflexes';
      case '2048':
        return isSpanish ? 'Números' : 'Numbers';
      case 'minesweeper':
        return isSpanish ? 'Lógica' : 'Logic';
      case 'breakout':
        return isSpanish ? 'Arcade' : 'Arcade';
      case 'hangman':
        return isSpanish ? 'Palabras' : 'Words';
      case 'tetris':
        return isSpanish ? 'Arcade Pro' : 'Arcade Pro';
      default:
        return '';
    }
  }
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) => AppStrings.supportedLocales.any(
    (l) => l.languageCode == locale.languageCode,
  );

  @override
  Future<AppStrings> load(Locale locale) async => AppStrings(locale);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppStrings> old) => false;
}
