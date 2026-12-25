// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct NotchNewsStrings {
    let title: String
    /// The resting choice in Settings, and the count it shows read aloud.
    let restingTitle: String
    let restingUnseenFormat: String
    /// One line for the Features page.
    let hubDescription: String
    let hackerNews: String
    let hackerNewsHint: String
    let minPoints: String
    let feeds: String
    let feedsHint: String
    let rejectedFormat: String
    let overLimitFormat: String
    /// The page with no source chosen, and its way to Settings.
    let noSources: String
    let openSettings: String
    let refresh: String
    let loading: String
    let loadFailedFormat: String
    let noHeadlines: String
    let discussion: String
    let pointsOne: String
    let pointsFew: String
    let pointsMany: String
    let commentsOne: String
    let commentsFew: String
    let commentsMany: String
    let agreement: CountAgreement

    func rejected(_ line: String) -> String { String(format: rejectedFormat, line) }
    func overLimit(_ count: Int) -> String { String(format: overLimitFormat, count) }
    func loadFailed(_ host: String) -> String { String(format: loadFailedFormat, host) }
    func restingUnseen(_ count: Int) -> String { String(format: restingUnseenFormat, count) }
    func points(_ count: Int) -> String { String(format: form(count, pointsOne, pointsFew, pointsMany), count) }
    func comments(_ count: Int) -> String { String(format: form(count, commentsOne, commentsFew, commentsMany), count) }

    private func form(_ count: Int, _ one: String, _ few: String, _ many: String) -> String {
        let magnitude = abs(count)
        switch agreement {
        case .oneAndMany:
            return magnitude == 1 ? one : many
        case .byWholeNumber:
            if magnitude == 1 { return one }
            return (2...4).contains(magnitude) ? few : many
        case .byLastDigits:
            if (11...14).contains(magnitude % 100) { return many }
            if magnitude % 10 == 1 { return one }
            return (2...4).contains(magnitude % 10) ? few : many
        }
    }
}

extension FeatureStrings {
    static func notchNews(_ language: AppLanguage) -> NotchNewsStrings {
        switch language {
        case .enUS: return NotchNewsStrings(
            title: "News",
            restingTitle: "Hacker News", restingUnseenFormat: "New on Hacker News: %d",
            hubDescription: "The newest headlines from Hacker News and the feeds you choose, in the Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Front-page stories with at least this many points.",
            minPoints: "Minimum points",
            feeds: "Feeds",
            feedsHint: "RSS or Atom feed addresses starting with https://, one per line, up to 10.",
            rejectedFormat: "Not an https:// address: %@",
            overLimitFormat: "Only the first %d feeds are read.",
            noSources: "Turn on Hacker News or add a feed to see headlines here.",
            openSettings: "News Settings…",
            refresh: "Refresh",
            loading: "Loading headlines…",
            loadFailedFormat: "Couldn’t load %@",
            noHeadlines: "No headlines yet.",
            discussion: "Discussion",
            pointsOne: "%d point", pointsFew: "%d points", pointsMany: "%d points",
            commentsOne: "%d comment", commentsFew: "%d comments", commentsMany: "%d comments",
            agreement: language.countAgreement
        )
        case .nl: return NotchNewsStrings(
            title: "Nieuws",
            restingTitle: "Hacker News", restingUnseenFormat: "Nieuw op Hacker News: %d",
            hubDescription: "De nieuwste koppen van Hacker News en de feeds die je kiest, in het Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Voorpaginaverhalen met minstens zoveel punten.",
            minPoints: "Minimum aantal punten",
            feeds: "Feeds",
            feedsHint: "Adressen van RSS- of Atom-feeds die met https:// beginnen, één per regel, maximaal 10.",
            rejectedFormat: "Geen https://-adres: %@",
            overLimitFormat: "Alleen de eerste %d feeds worden gelezen.",
            noSources: "Zet Hacker News aan of voeg een feed toe om hier koppen te zien.",
            openSettings: "Nieuwsinstellingen…",
            refresh: "Vernieuwen",
            loading: "Koppen laden…",
            loadFailedFormat: "Kan %@ niet laden",
            noHeadlines: "Nog geen koppen.",
            discussion: "Discussie",
            pointsOne: "%d punt", pointsFew: "%d punten", pointsMany: "%d punten",
            commentsOne: "%d reactie", commentsFew: "%d reacties", commentsMany: "%d reacties",
            agreement: language.countAgreement
        )
        case .ptBR: return NotchNewsStrings(
            title: "Notícias",
            restingTitle: "Hacker News", restingUnseenFormat: "Novidades no Hacker News: %d",
            hubDescription: "As manchetes mais recentes do Hacker News e dos feeds que você escolher, na Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Histórias da primeira página com pelo menos esta pontuação.",
            minPoints: "Pontos mínimos",
            feeds: "Feeds",
            feedsHint: "Endereços de feeds RSS ou Atom começando com https://, um por linha, até 10.",
            rejectedFormat: "Não é um endereço https://: %@",
            overLimitFormat: "Só os primeiros %d feeds são lidos.",
            noSources: "Ative o Hacker News ou adicione um feed para ver manchetes aqui.",
            openSettings: "Ajustes de Notícias…",
            refresh: "Atualizar",
            loading: "Carregando manchetes…",
            loadFailedFormat: "Não foi possível carregar %@",
            noHeadlines: "Nenhuma manchete ainda.",
            discussion: "Discussão",
            pointsOne: "%d ponto", pointsFew: "%d pontos", pointsMany: "%d pontos",
            commentsOne: "%d comentário", commentsFew: "%d comentários", commentsMany: "%d comentários",
            agreement: language.countAgreement
        )
        case .tr: return NotchNewsStrings(
            title: "Haberler",
            restingTitle: "Hacker News", restingUnseenFormat: "Hacker News’te yeni: %d",
            hubDescription: "Hacker News’tan ve seçtiğiniz akışlardan en yeni başlıklar, Dynamic Island’da.",
            hackerNews: "Hacker News",
            hackerNewsHint: "En az bu kadar puanı olan ön sayfa haberleri.",
            minPoints: "En az puan",
            feeds: "Akışlar",
            feedsHint: "https:// ile başlayan RSS veya Atom akış adresleri, her satıra bir tane, en fazla 10.",
            rejectedFormat: "https:// adresi değil: %@",
            overLimitFormat: "Yalnızca ilk %d akış okunur.",
            noSources: "Burada başlıkları görmek için Hacker News’ı açın veya bir akış ekleyin.",
            openSettings: "Haber Ayarları…",
            refresh: "Yenile",
            loading: "Başlıklar yükleniyor…",
            loadFailedFormat: "%@ yüklenemedi",
            noHeadlines: "Henüz başlık yok.",
            discussion: "Tartışma",
            pointsOne: "%d puan", pointsFew: "%d puan", pointsMany: "%d puan",
            commentsOne: "%d yorum", commentsFew: "%d yorum", commentsMany: "%d yorum",
            agreement: language.countAgreement
        )
        case .ru: return NotchNewsStrings(
            title: "Новости",
            restingTitle: "Hacker News", restingUnseenFormat: "Новое на Hacker News: %d",
            hubDescription: "Свежие заголовки Hacker News и выбранных вами лент в Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Истории с первой страницы, набравшие не меньше этого числа очков.",
            minPoints: "Минимум очков",
            feeds: "Ленты",
            feedsHint: "Адреса лент RSS или Atom, начинающиеся с https://, по одному в строке, не больше 10.",
            rejectedFormat: "Не адрес https://: %@",
            overLimitFormat: "Читаются только первые %d лент.",
            noSources: "Включите Hacker News или добавьте ленту, чтобы видеть здесь заголовки.",
            openSettings: "Настройки новостей…",
            refresh: "Обновить",
            loading: "Загрузка заголовков…",
            loadFailedFormat: "Не удалось загрузить %@",
            noHeadlines: "Заголовков пока нет.",
            discussion: "Обсуждение",
            pointsOne: "%d очко", pointsFew: "%d очка", pointsMany: "%d очков",
            commentsOne: "%d комментарий", commentsFew: "%d комментария", commentsMany: "%d комментариев",
            agreement: language.countAgreement
        )
        case .es: return NotchNewsStrings(
            title: "Noticias",
            restingTitle: "Hacker News", restingUnseenFormat: "Novedades en Hacker News: %d",
            hubDescription: "Los titulares más recientes de Hacker News y de los feeds que elijas, en la Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Historias de la portada con al menos estos puntos.",
            minPoints: "Puntos mínimos",
            feeds: "Feeds",
            feedsHint: "Direcciones de feeds RSS o Atom que empiecen por https://, una por línea, hasta 10.",
            rejectedFormat: "No es una dirección https://: %@",
            overLimitFormat: "Solo se leen los primeros %d feeds.",
            noSources: "Activa Hacker News o añade un feed para ver titulares aquí.",
            openSettings: "Ajustes de Noticias…",
            refresh: "Actualizar",
            loading: "Cargando titulares…",
            loadFailedFormat: "No se pudo cargar %@",
            noHeadlines: "Todavía no hay titulares.",
            discussion: "Debate",
            pointsOne: "%d punto", pointsFew: "%d puntos", pointsMany: "%d puntos",
            commentsOne: "%d comentario", commentsFew: "%d comentarios", commentsMany: "%d comentarios",
            agreement: language.countAgreement
        )
        case .sk: return NotchNewsStrings(
            title: "Správy",
            restingTitle: "Hacker News", restingUnseenFormat: "Nové na Hacker News: %d",
            hubDescription: "Najnovšie titulky z Hacker News a z kanálov, ktoré si vyberiete, v Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Príspevky z titulnej strany aspoň s toľkoto bodmi.",
            minPoints: "Minimum bodov",
            feeds: "Kanály",
            feedsHint: "Adresy kanálov RSS alebo Atom začínajúce na https://, jedna na riadok, najviac 10.",
            rejectedFormat: "Nie je adresa https://: %@",
            overLimitFormat: "Číta sa len prvých %d kanálov.",
            noSources: "Zapnite Hacker News alebo pridajte kanál, aby sa tu zobrazili titulky.",
            openSettings: "Nastavenia správ…",
            refresh: "Obnoviť",
            loading: "Načítavajú sa titulky…",
            loadFailedFormat: "%@ sa nepodarilo načítať",
            noHeadlines: "Zatiaľ žiadne titulky.",
            discussion: "Diskusia",
            pointsOne: "%d bod", pointsFew: "%d body", pointsMany: "%d bodov",
            commentsOne: "%d komentár", commentsFew: "%d komentáre", commentsMany: "%d komentárov",
            agreement: language.countAgreement
        )
        case .cs: return NotchNewsStrings(
            title: "Zprávy",
            restingTitle: "Hacker News", restingUnseenFormat: "Nové na Hacker News: %d",
            hubDescription: "Nejnovější titulky z Hacker News a z kanálů, které si vyberete, v Dynamic Islandu.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Příspěvky z titulní strany alespoň s tolika body.",
            minPoints: "Minimum bodů",
            feeds: "Kanály",
            feedsHint: "Adresy kanálů RSS nebo Atom začínající na https://, jedna na řádek, nejvýše 10.",
            rejectedFormat: "Není adresa https://: %@",
            overLimitFormat: "Čte se jen prvních %d kanálů.",
            noSources: "Zapněte Hacker News nebo přidejte kanál, aby se tu zobrazily titulky.",
            openSettings: "Nastavení zpráv…",
            refresh: "Obnovit",
            loading: "Načítají se titulky…",
            loadFailedFormat: "%@ se nepodařilo načíst",
            noHeadlines: "Zatím žádné titulky.",
            discussion: "Diskuse",
            pointsOne: "%d bod", pointsFew: "%d body", pointsMany: "%d bodů",
            commentsOne: "%d komentář", commentsFew: "%d komentáře", commentsMany: "%d komentářů",
            agreement: language.countAgreement
        )
        case .de: return NotchNewsStrings(
            title: "News",
            restingTitle: "Hacker News", restingUnseenFormat: "Neu auf Hacker News: %d",
            hubDescription: "Die neuesten Schlagzeilen von Hacker News und den Feeds deiner Wahl, in der Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Beiträge der Titelseite mit mindestens so vielen Punkten.",
            minPoints: "Mindestpunkte",
            feeds: "Feeds",
            feedsHint: "Adressen von RSS- oder Atom-Feeds, die mit https:// beginnen, eine pro Zeile, bis zu 10.",
            rejectedFormat: "Keine https://-Adresse: %@",
            overLimitFormat: "Nur die ersten %d Feeds werden gelesen.",
            noSources: "Schalte Hacker News ein oder füge einen Feed hinzu, um hier Schlagzeilen zu sehen.",
            openSettings: "News-Einstellungen…",
            refresh: "Aktualisieren",
            loading: "Schlagzeilen werden geladen…",
            loadFailedFormat: "%@ konnte nicht geladen werden",
            noHeadlines: "Noch keine Schlagzeilen.",
            discussion: "Diskussion",
            pointsOne: "%d Punkt", pointsFew: "%d Punkte", pointsMany: "%d Punkte",
            commentsOne: "%d Kommentar", commentsFew: "%d Kommentare", commentsMany: "%d Kommentare",
            agreement: language.countAgreement
        )
        case .fr: return NotchNewsStrings(
            title: "Actualités",
            restingTitle: "Hacker News", restingUnseenFormat: "Nouveautés sur Hacker News : %d",
            hubDescription: "Les derniers titres de Hacker News et des flux de votre choix, dans la Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Les articles de la une ayant au moins ce nombre de points.",
            minPoints: "Points minimum",
            feeds: "Flux",
            feedsHint: "Adresses de flux RSS ou Atom commençant par https://, une par ligne, jusqu’à 10.",
            rejectedFormat: "Pas une adresse https:// : %@",
            overLimitFormat: "Seuls les %d premiers flux sont lus.",
            noSources: "Activez Hacker News ou ajoutez un flux pour voir des titres ici.",
            openSettings: "Réglages des actualités…",
            refresh: "Actualiser",
            loading: "Chargement des titres…",
            loadFailedFormat: "Impossible de charger %@",
            noHeadlines: "Pas encore de titres.",
            discussion: "Discussion",
            pointsOne: "%d point", pointsFew: "%d points", pointsMany: "%d points",
            commentsOne: "%d commentaire", commentsFew: "%d commentaires", commentsMany: "%d commentaires",
            agreement: language.countAgreement
        )
        case .it: return NotchNewsStrings(
            title: "Notizie",
            restingTitle: "Hacker News", restingUnseenFormat: "Novità su Hacker News: %d",
            hubDescription: "I titoli più recenti di Hacker News e dei feed che scegli, nella Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Storie in prima pagina con almeno questi punti.",
            minPoints: "Punti minimi",
            feeds: "Feed",
            feedsHint: "Indirizzi di feed RSS o Atom che iniziano con https://, uno per riga, fino a 10.",
            rejectedFormat: "Non è un indirizzo https://: %@",
            overLimitFormat: "Vengono letti solo i primi %d feed.",
            noSources: "Attiva Hacker News o aggiungi un feed per vedere i titoli qui.",
            openSettings: "Impostazioni Notizie…",
            refresh: "Aggiorna",
            loading: "Caricamento dei titoli…",
            loadFailedFormat: "Impossibile caricare %@",
            noHeadlines: "Ancora nessun titolo.",
            discussion: "Discussione",
            pointsOne: "%d punto", pointsFew: "%d punti", pointsMany: "%d punti",
            commentsOne: "%d commento", commentsFew: "%d commenti", commentsMany: "%d commenti",
            agreement: language.countAgreement
        )
        case .ja: return NotchNewsStrings(
            title: "ニュース",
            restingTitle: "Hacker News", restingUnseenFormat: "Hacker Newsの新着: %d",
            hubDescription: "Hacker Newsと選んだフィードの最新の見出しをDynamic Islandに表示します。",
            hackerNews: "Hacker News",
            hackerNewsHint: "このポイント以上のトップページの記事。",
            minPoints: "最小ポイント",
            feeds: "フィード",
            feedsHint: "https://で始まるRSSまたはAtomフィードのアドレスを1行に1つ、最大10件。",
            rejectedFormat: "https://のアドレスではありません: %@",
            overLimitFormat: "最初の%d件のフィードだけが読み込まれます。",
            noSources: "Hacker Newsをオンにするかフィードを追加すると、ここに見出しが表示されます。",
            openSettings: "ニュースの設定…",
            refresh: "更新",
            loading: "見出しを読み込み中…",
            loadFailedFormat: "%@を読み込めませんでした",
            noHeadlines: "まだ見出しはありません。",
            discussion: "ディスカッション",
            pointsOne: "%dポイント", pointsFew: "%dポイント", pointsMany: "%dポイント",
            commentsOne: "%d件のコメント", commentsFew: "%d件のコメント", commentsMany: "%d件のコメント",
            agreement: language.countAgreement
        )
        case .ko: return NotchNewsStrings(
            title: "뉴스",
            restingTitle: "Hacker News", restingUnseenFormat: "Hacker News 새 글: %d",
            hubDescription: "Hacker News와 선택한 피드의 최신 헤드라인을 Dynamic Island에 보여 줍니다.",
            hackerNews: "Hacker News",
            hackerNewsHint: "이 점수 이상인 첫 페이지 글.",
            minPoints: "최소 점수",
            feeds: "피드",
            feedsHint: "https://로 시작하는 RSS 또는 Atom 피드 주소를 한 줄에 하나씩, 최대 10개.",
            rejectedFormat: "https:// 주소가 아닙니다: %@",
            overLimitFormat: "처음 %d개의 피드만 읽습니다.",
            noSources: "Hacker News를 켜거나 피드를 추가하면 여기에 헤드라인이 표시됩니다.",
            openSettings: "뉴스 설정…",
            refresh: "새로 고침",
            loading: "헤드라인 불러오는 중…",
            loadFailedFormat: "%@을(를) 불러올 수 없습니다",
            noHeadlines: "아직 헤드라인이 없습니다.",
            discussion: "토론",
            pointsOne: "%d점", pointsFew: "%d점", pointsMany: "%d점",
            commentsOne: "댓글 %d개", commentsFew: "댓글 %d개", commentsMany: "댓글 %d개",
            agreement: language.countAgreement
        )
        case .uk: return NotchNewsStrings(
            title: "Новини",
            restingTitle: "Hacker News", restingUnseenFormat: "Нове на Hacker News: %d",
            hubDescription: "Найновіші заголовки з Hacker News і вибраних вами стрічок у Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Дописи з першої сторінки щонайменше з такою кількістю балів.",
            minPoints: "Мінімум балів",
            feeds: "Стрічки",
            feedsHint: "Адреси стрічок RSS або Atom, що починаються з https://, по одній у рядку, не більше 10.",
            rejectedFormat: "Не адреса https://: %@",
            overLimitFormat: "Читаються лише перші %d стрічок.",
            noSources: "Увімкніть Hacker News або додайте стрічку, щоб бачити тут заголовки.",
            openSettings: "Налаштування новин…",
            refresh: "Оновити",
            loading: "Завантаження заголовків…",
            loadFailedFormat: "Не вдалося завантажити %@",
            noHeadlines: "Заголовків поки немає.",
            discussion: "Обговорення",
            pointsOne: "%d бал", pointsFew: "%d бали", pointsMany: "%d балів",
            commentsOne: "%d коментар", commentsFew: "%d коментарі", commentsMany: "%d коментарів",
            agreement: language.countAgreement
        )
        case .zhHans: return NotchNewsStrings(
            title: "新闻",
            restingTitle: "Hacker News", restingUnseenFormat: "Hacker News 新文章：%d",
            hubDescription: "在灵动岛中显示 Hacker News 和所选订阅源的最新标题。",
            hackerNews: "Hacker News",
            hackerNewsHint: "首页中至少达到此分数的文章。",
            minPoints: "最低分数",
            feeds: "订阅源",
            feedsHint: "以 https:// 开头的 RSS 或 Atom 订阅源地址，每行一个，最多 10 个。",
            rejectedFormat: "不是 https:// 地址：%@",
            overLimitFormat: "只读取前 %d 个订阅源。",
            noSources: "打开 Hacker News 或添加订阅源，即可在这里看到标题。",
            openSettings: "新闻设置…",
            refresh: "刷新",
            loading: "正在载入标题…",
            loadFailedFormat: "无法载入 %@",
            noHeadlines: "还没有标题。",
            discussion: "讨论",
            pointsOne: "%d 分", pointsFew: "%d 分", pointsMany: "%d 分",
            commentsOne: "%d 条评论", commentsFew: "%d 条评论", commentsMany: "%d 条评论",
            agreement: language.countAgreement
        )
        case .zhTW: return NotchNewsStrings(
            title: "新聞",
            restingTitle: "Hacker News", restingUnseenFormat: "Hacker News 新文章：%d",
            hubDescription: "在動態島中顯示 Hacker News 和所選訂閱來源的最新標題。",
            hackerNews: "Hacker News",
            hackerNewsHint: "首頁中至少達到此分數的文章。",
            minPoints: "最低分數",
            feeds: "訂閱來源",
            feedsHint: "以 https:// 開頭的 RSS 或 Atom 訂閱來源網址，每行一個，最多 10 個。",
            rejectedFormat: "不是 https:// 網址：%@",
            overLimitFormat: "只讀取前 %d 個訂閱來源。",
            noSources: "開啟 Hacker News 或加入訂閱來源，即可在這裡看到標題。",
            openSettings: "新聞設定…",
            refresh: "重新整理",
            loading: "正在載入標題…",
            loadFailedFormat: "無法載入 %@",
            noHeadlines: "還沒有標題。",
            discussion: "討論",
            pointsOne: "%d 分", pointsFew: "%d 分", pointsMany: "%d 分",
            commentsOne: "%d 則留言", commentsFew: "%d 則留言", commentsMany: "%d 則留言",
            agreement: language.countAgreement
        )
        case .zhHK: return NotchNewsStrings(
            title: "新聞",
            restingTitle: "Hacker News", restingUnseenFormat: "Hacker News 新文章：%d",
            hubDescription: "在動態島中顯示 Hacker News 和所選訂閱來源的最新標題。",
            hackerNews: "Hacker News",
            hackerNewsHint: "首頁中至少達到此分數的文章。",
            minPoints: "最低分數",
            feeds: "訂閱來源",
            feedsHint: "以 https:// 開頭的 RSS 或 Atom 訂閱來源網址，每行一個，最多 10 個。",
            rejectedFormat: "不是 https:// 網址：%@",
            overLimitFormat: "只讀取首 %d 個訂閱來源。",
            noSources: "開啟 Hacker News 或加入訂閱來源，即可在這裡看到標題。",
            openSettings: "新聞設定…",
            refresh: "重新整理",
            loading: "正在載入標題…",
            loadFailedFormat: "無法載入 %@",
            noHeadlines: "仍未有標題。",
            discussion: "討論",
            pointsOne: "%d 分", pointsFew: "%d 分", pointsMany: "%d 分",
            commentsOne: "%d 則留言", commentsFew: "%d 則留言", commentsMany: "%d 則留言",
            agreement: language.countAgreement
        )
        case .ca: return NotchNewsStrings(
            title: "Notícies",
            restingTitle: "Hacker News", restingUnseenFormat: "Novetats a Hacker News: %d",
            hubDescription: "Els titulars més recents de Hacker News i dels canals que triïs, a la Dynamic Island.",
            hackerNews: "Hacker News",
            hackerNewsHint: "Històries de la portada amb almenys aquests punts.",
            minPoints: "Punts mínims",
            feeds: "Canals",
            feedsHint: "Adreces de canals RSS o Atom que comencin per https://, una per línia, fins a 10.",
            rejectedFormat: "No és una adreça https://: %@",
            overLimitFormat: "Només es llegeixen els primers %d canals.",
            noSources: "Activa Hacker News o afegeix un canal per veure titulars aquí.",
            openSettings: "Configuració de Notícies…",
            refresh: "Actualitza",
            loading: "S’estan carregant els titulars…",
            loadFailedFormat: "No s’ha pogut carregar %@",
            noHeadlines: "Encara no hi ha titulars.",
            discussion: "Debat",
            pointsOne: "%d punt", pointsFew: "%d punts", pointsMany: "%d punts",
            commentsOne: "%d comentari", commentsFew: "%d comentaris", commentsMany: "%d comentaris",
            agreement: language.countAgreement
        )
        }
    }
}
