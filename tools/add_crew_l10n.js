// Purpose: add F11 MENUS tab strings and Crew Phase 1 chrome to all 10 Horizon tables.
// Author: Moragar. Last modified: 2026-12-26.
"use strict";
const fs = require("fs");
const path = require("path");
const dir = path.join(__dirname, "..", "Data", "SFSE", "Plugins", "HorizonUI", "Localization");
const tabs = {
	en: "MENUS", de: "MENÜS", fr: "MENUS", it: "MENU", es: "MENÚS",
	"es-mx": "MENÚS", ja: "メニュー", pl: "MENU", "pt-br": "MENUS", "zh-cn": "菜单"
};
const crew = {
	en: {
		title: "CREW ROSTER", subtitle: "ROSTER  ·  BOARD  ·  MATRIX",
		viewRoster: "ROSTER", viewBoard: "BOARD", viewMatrix: "MATRIX",
		filtAll: "ALL", filtShip: "SHIP", filtCurrent: "CURRENT OUTPOST", filtOutpost: "OUTPOST", filtUnassigned: "UNASSIGNED",
		search: "Search crew, skills, assignments...", columns: "COLUMNS",
		unassigned: "UNASSIGNED", companion: "COMPANION", elite: "ELITE", crew: "CREW", unknown: "UNKNOWN",
		detail: "CREW DETAIL", skills: "SKILLS", rank: "RANK", active: "ACTIVE", inactive: "INACTIVE",
		preview: "LIVE PREVIEW", assign: "ASSIGN", unassign: "UNASSIGN",
		slotCost: "SLOTS", free: "FREE", new: "NEW", locked: "REASSIGN DISABLED", here: "CURRENT OUTPOST",
		noCrew: "No crew match this filter.", capWait: "Slot counts appear in the game assign popup.",
		hint: "ASSIGN opens the game popup. BACK closes."
	},
	de: {
		title: "CREWLISTE", subtitle: "LISTE  ·  TAFEL  ·  MATRIX",
		viewRoster: "LISTE", viewBoard: "TAFEL", viewMatrix: "MATRIX",
		filtAll: "ALLE", filtShip: "SCHIFF", filtCurrent: "AKTUELLER AUSSENPOSTEN", filtOutpost: "AUSSENPOSTEN", filtUnassigned: "NICHT ZUGEWIESEN",
		search: "Crew, Skills, Zuweisungen suchen...", columns: "SPALTEN",
		unassigned: "NICHT ZUGEWIESEN", companion: "BEGLEITER", elite: "ELITE", crew: "CREW", unknown: "UNBEKANNT",
		detail: "CREWDETAILS", skills: "SKILLS", rank: "RANG", active: "AKTIV", inactive: "INAKTIV",
		preview: "LIVE-VORSCHAU", assign: "ZUWEISEN", unassign: "ENTFERNEN",
		slotCost: "PLÄTZE", free: "FREI", new: "NEU", locked: "ZUWEISUNG GESPERRT", here: "AKTUELLER AUSSENPOSTEN",
		noCrew: "Keine Crew passt zu diesem Filter.", capWait: "Platzzahlen erscheinen im Zuweisungsfenster des Spiels.",
		hint: "ZUWEISEN öffnet das Spielfenster. ZURÜCK schließt."
	},
	fr: {
		title: "ÉQUIPAGE", subtitle: "LISTE  ·  TABLEAU  ·  MATRICE",
		viewRoster: "LISTE", viewBoard: "TABLEAU", viewMatrix: "MATRICE",
		filtAll: "TOUS", filtShip: "VAISSEAU", filtCurrent: "AVANT-POSTE ACTUEL", filtOutpost: "AVANT-POSTE", filtUnassigned: "NON ASSIGNÉ",
		search: "Rechercher équipage, compétences, affectations...", columns: "COLONNES",
		unassigned: "NON ASSIGNÉ", companion: "COMPAGNON", elite: "ÉLITE", crew: "ÉQUIPAGE", unknown: "INCONNU",
		detail: "DÉTAIL", skills: "COMPÉTENCES", rank: "RANG", active: "ACTIF", inactive: "INACTIF",
		preview: "APERÇU 3D", assign: "ASSIGNER", unassign: "RETIRER",
		slotCost: "PLACES", free: "LIBRE", new: "NOUVEAU", locked: "RÉAFFECTATION BLOQUÉE", here: "AVANT-POSTE ACTUEL",
		noCrew: "Aucun membre ne correspond à ce filtre.", capWait: "Les places s'affichent dans la fenêtre d'assignation du jeu.",
		hint: "ASSIGNER ouvre la fenêtre du jeu. RETOUR ferme."
	},
	it: {
		title: "EQUIPAGGIO", subtitle: "ELENCO  ·  BACHECA  ·  MATRICE",
		viewRoster: "ELENCO", viewBoard: "BACHECA", viewMatrix: "MATRICE",
		filtAll: "TUTTI", filtShip: "NAVE", filtCurrent: "AVAMPOSTO ATTUALE", filtOutpost: "AVAMPOSTO", filtUnassigned: "NON ASSEGNATO",
		search: "Cerca equipaggio, abilità, assegnazioni...", columns: "COLONNE",
		unassigned: "NON ASSEGNATO", companion: "COMPAGNO", elite: "ELITE", crew: "EQUIPAGGIO", unknown: "SCONOSCIUTO",
		detail: "DETTAGLIO", skills: "ABILITÀ", rank: "GRADO", active: "ATTIVO", inactive: "INATTIVO",
		preview: "ANTEPRIMA 3D", assign: "ASSEGNA", unassign: "RIMUOVI",
		slotCost: "POSTI", free: "LIBERI", new: "NUOVO", locked: "RIASSEGNAZIONE BLOCCATA", here: "AVAMPOSTO ATTUALE",
		noCrew: "Nessun membro corrisponde a questo filtro.", capWait: "I posti compaiono nella finestra di assegnazione del gioco.",
		hint: "ASSEGNA apre la finestra del gioco. INDIETRO chiude."
	},
	es: {
		title: "TRIPULACIÓN", subtitle: "LISTA  ·  TABLERO  ·  MATRIZ",
		viewRoster: "LISTA", viewBoard: "TABLERO", viewMatrix: "MATRIZ",
		filtAll: "TODOS", filtShip: "NAVE", filtCurrent: "PUESTO ACTUAL", filtOutpost: "PUESTO", filtUnassigned: "SIN ASIGNAR",
		search: "Buscar tripulación, habilidades, asignaciones...", columns: "COLUMNAS",
		unassigned: "SIN ASIGNAR", companion: "COMPAÑERO", elite: "ÉLITE", crew: "TRIPULACIÓN", unknown: "DESCONOCIDO",
		detail: "DETALLE", skills: "HABILIDADES", rank: "RANGO", active: "ACTIVA", inactive: "INACTIVA",
		preview: "VISTA 3D", assign: "ASIGNAR", unassign: "QUITAR",
		slotCost: "PLAZAS", free: "LIBRES", new: "NUEVO", locked: "REASIGNACIÓN BLOQUEADA", here: "PUESTO ACTUAL",
		noCrew: "Nadie coincide con este filtro.", capWait: "Las plazas aparecen en la ventana de asignación del juego.",
		hint: "ASIGNAR abre la ventana del juego. ATRÁS cierra."
	},
	"es-mx": {
		title: "TRIPULACIÓN", subtitle: "LISTA  ·  TABLERO  ·  MATRIZ",
		viewRoster: "LISTA", viewBoard: "TABLERO", viewMatrix: "MATRIZ",
		filtAll: "TODOS", filtShip: "NAVE", filtCurrent: "PUESTO ACTUAL", filtOutpost: "PUESTO", filtUnassigned: "SIN ASIGNAR",
		search: "Buscar tripulación, habilidades, asignaciones...", columns: "COLUMNAS",
		unassigned: "SIN ASIGNAR", companion: "COMPAÑERO", elite: "ÉLITE", crew: "TRIPULACIÓN", unknown: "DESCONOCIDO",
		detail: "DETALLE", skills: "HABILIDADES", rank: "RANGO", active: "ACTIVA", inactive: "INACTIVA",
		preview: "VISTA 3D", assign: "ASIGNAR", unassign: "QUITAR",
		slotCost: "PLAZAS", free: "LIBRES", new: "NUEVO", locked: "REASIGNACIÓN BLOQUEADA", here: "PUESTO ACTUAL",
		noCrew: "Nadie coincide con este filtro.", capWait: "Los lugares aparecen en la ventana de asignación del juego.",
		hint: "ASIGNAR abre la ventana del juego. ATRÁS cierra."
	},
	ja: {
		title: "クルー名簿", subtitle: "名簿  ·  配置  ·  スキル",
		viewRoster: "名簿", viewBoard: "配置", viewMatrix: "スキル",
		filtAll: "すべて", filtShip: "船", filtCurrent: "現在の前哨基地", filtOutpost: "前哨基地", filtUnassigned: "未配属",
		search: "クルー、スキル、配属を検索...", columns: "列",
		unassigned: "未配属", companion: "仲間", elite: "エリート", crew: "クルー", unknown: "不明",
		detail: "クルー詳細", skills: "スキル", rank: "ランク", active: "有効", inactive: "無効",
		preview: "3Dプレビュー", assign: "配属", unassign: "解除",
		slotCost: "枠", free: "空き", new: "新規", locked: "再配属不可", here: "現在の前哨基地",
		noCrew: "この条件に合うクルーはいません。", capWait: "枠の数はゲームの配属画面に表示されます。",
		hint: "配属はゲームの画面を開きます。戻るで閉じます。"
	},
	pl: {
		title: "ZAŁOGA", subtitle: "LISTA  ·  TABLICA  ·  MACIERZ",
		viewRoster: "LISTA", viewBoard: "TABLICA", viewMatrix: "MACIERZ",
		filtAll: "WSZYSCY", filtShip: "STATEK", filtCurrent: "BIEŻĄCA PLACÓWKA", filtOutpost: "PLACÓWKA", filtUnassigned: "NIEPRZYDZIELENI",
		search: "Szukaj załogi, umiejętności, przydziałów...", columns: "KOLUMNY",
		unassigned: "NIEPRZYDZIELONY", companion: "TOWARZYSZ", elite: "ELITA", crew: "ZAŁOGA", unknown: "NIEZNANY",
		detail: "SZCZEGÓŁY", skills: "UMIEJĘTNOŚCI", rank: "RANGA", active: "AKTYWNA", inactive: "NIEAKTYWNA",
		preview: "PODGLĄD 3D", assign: "PRZYDZIEL", unassign: "USUŃ",
		slotCost: "MIEJSCA", free: "WOLNE", new: "NOWY", locked: "PRZYDZIAŁ ZABLOKOWANY", here: "BIEŻĄCA PLACÓWKA",
		noCrew: "Nikt nie pasuje do tego filtra.", capWait: "Liczba miejsc pojawia się w oknie przydziału gry.",
		hint: "PRZYDZIEL otwiera okno gry. WSTECZ zamyka."
	},
	"pt-br": {
		title: "TRIPULAÇÃO", subtitle: "LISTA  ·  QUADRO  ·  MATRIZ",
		viewRoster: "LISTA", viewBoard: "QUADRO", viewMatrix: "MATRIZ",
		filtAll: "TODOS", filtShip: "NAVE", filtCurrent: "POSTO ATUAL", filtOutpost: "POSTO", filtUnassigned: "SEM FUNÇÃO",
		search: "Buscar tripulação, perícias, funções...", columns: "COLUNAS",
		unassigned: "SEM FUNÇÃO", companion: "COMPANHEIRO", elite: "ELITE", crew: "TRIPULAÇÃO", unknown: "DESCONHECIDO",
		detail: "DETALHE", skills: "PERÍCIAS", rank: "NÍVEL", active: "ATIVA", inactive: "INATIVA",
		preview: "VISUAL 3D", assign: "DESIGNAR", unassign: "REMOVER",
		slotCost: "VAGAS", free: "LIVRES", new: "NOVO", locked: "REDESIGNAÇÃO BLOQUEADA", here: "POSTO ATUAL",
		noCrew: "Ninguém corresponde a este filtro.", capWait: "As vagas aparecem na janela de designação do jogo.",
		hint: "DESIGNAR abre a janela do jogo. VOLTAR fecha."
	},
	"zh-cn": {
		title: "船员名册", subtitle: "名册  ·  看板  ·  技能",
		viewRoster: "名册", viewBoard: "看板", viewMatrix: "技能",
		filtAll: "全部", filtShip: "飞船", filtCurrent: "当前前哨站", filtOutpost: "前哨站", filtUnassigned: "未分配",
		search: "搜索船员、技能、分配...", columns: "列",
		unassigned: "未分配", companion: "同伴", elite: "精英", crew: "船员", unknown: "未知",
		detail: "船员详情", skills: "技能", rank: "等级", active: "生效", inactive: "未生效",
		preview: "3D预览", assign: "分配", unassign: "取消分配",
		slotCost: "席位", free: "空余", new: "新", locked: "无法重新分配", here: "当前前哨站",
		noCrew: "没有符合此筛选的船员。", capWait: "席位数量会显示在游戏的分配窗口中。",
		hint: "分配会打开游戏窗口。返回可关闭。"
	}
};

for (const code of Object.keys(tabs)) {
	const file = path.join(dir, code + ".json");
	const raw = fs.readFileSync(file, "utf8");
	const j = JSON.parse(raw);
	if (!j.settings) j.settings = {};
	if (!j.settings.tabs) j.settings.tabs = {};
	j.settings.tabs.menus = tabs[code];
	j.crew = crew[code];
	fs.writeFileSync(file, JSON.stringify(j, null, 2) + "\n", "utf8");
	console.log("updated " + code);
}
