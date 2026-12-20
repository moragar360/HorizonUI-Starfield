package
{
   import flash.display.Graphics;
   import flash.display.Sprite;
   import flash.system.Capabilities;
   import flash.text.TextField;

   // Purpose: select many parts across the open tab, the current pill/Find view, or
   //    all categories, and set Maker, Type, Tag, or Move to category at once.
   // Inputs: browser rows (bulkRows / partRows), tab list (bulkTabs), and HsbAssign
   //    dropdown sources. Filters: scope pills, in-modal TAB dropdown, and search box.
   // Outputs: one saveAssign call. The plugin writes makers_user.json once, later,
   //    off the UI thread. All chrome and list rows are pooled (POOL = 12); no
   //    per-frame work, no timers, no frame listeners, and no full display-list rebuilds.
   // Dependencies: HsbAssign, HsbBrowser (bulkRows, bulkTabs, partRows, tagNames,
   //    categoryChoices, customCategoryNames, assignLine, saveAssign, addMaker),
   //    HsbDialog (menuLater, askName), HsbKit, HorizonShipBuilder.
   // Author: Moragar. Last modified: 2026-12-19.
   public class HsbBulk extends HsbBox
   {
      private static const POOL:int = 12;
      private static const ROW:Number = 34;

      // Ten interface languages for Bulk Assign. American English is the source.
      internal static const BULK_WORDS:Object = {
         "en":{
            "title":"BULK ASSIGN",
            "subtitle":"Set Maker, Type, Tag and Category for many parts at once",
            "scope":"SCOPE",
            "scopeTab":"CATEGORY",
            "scopeFiltered":"PILL / FIND",
            "scopeAll":"ALL",
            "allCats":"ALL CATEGORIES",
            "tabPrefix":"CATEGORY",
            "scopeTag":"TAG",
            "tagPrefix":"TAG",
            "noTags":"No parts have a tag yet.",
            "filterPill":"Pill",
            "filterFind":"Find",
            "filterHint":"Filter parts...",
            "selectAll":"SELECT ALL",
            "clear":"CLEAR",
            "selected":"SELECTED",
            "colSelect":"SELECT",
            "colPart":"PART",
            "colCurrent":"CURRENT MAKER \u00B7 TYPE \u00B7 TAG",
            "unassigned":"Unassigned",
            "empty":"No parts match this view.",
            "panelTitle":"ASSIGN TO {n} SELECTED PARTS",
            "panelSub":"Leave any field on \"Keep existing\" to skip it.",
            "maker":"Maker",
            "type":"Type",
            "tag":"Tag",
            "moveCat":"Move to category",
            "keep":"Keep existing",
            "none":"(none)",
            "noneMaker":"(none) \u2014 clears the maker",
            "noneType":"(none) \u2014 clears the type",
            "noneTag":"(none) \u2014 clears the tag",
            "noneCat":"(none) \u2014 clears the category",
            "custom":"Custom\u2026",
            "newMaker":"Type a new maker\u2026",
            "catNote":"The parts move to this category in Horizon's list and Find. The game places them from their own category.",
            "willChange":"Will change:",
            "noChanges":"No fields set to change yet.",
            "staySame":"Stay as they are on each part:",
            "selectPrompt":"Select one or more parts on the left.",
            "cancel":"CANCEL",
            "applyN":"APPLY TO {n} PARTS",
            "saved":"Saved {n} parts.",
            "keyToggle":"TOGGLE",
            "keyApply":"APPLY",
            "keyCancel":"CANCEL"
         },
         "de":{
            "title":"SAMMELZUWEISUNG",
            "subtitle":"Hersteller, Typ, Tag und Kategorie f\u00fcr viele Teile gleichzeitig festlegen",
            "scope":"BEREICH",
            "scopeTab":"KATEGORIE",
            "scopeFiltered":"FILTER / SUCHE",
            "scopeAll":"ALLE",
            "allCats":"ALLE KATEGORIEN",
            "tabPrefix":"KATEGORIE",
            "scopeTag":"TAG",
            "tagPrefix":"TAG",
            "noTags":"Noch hat kein Teil einen Tag.",
            "filterPill":"Filter",
            "filterFind":"Suche",
            "filterHint":"Teile filtern...",
            "selectAll":"ALLE W\u00c4HLEN",
            "clear":"LEEREN",
            "selected":"GEW\u00c4HLT",
            "colSelect":"WAHL",
            "colPart":"TEIL",
            "colCurrent":"HERSTELLER \u00B7 TYP \u00B7 TAG",
            "unassigned":"Nicht zugewiesen",
            "empty":"Keine Teile in dieser Ansicht.",
            "panelTitle":"{n} GEW\u00c4HLTEN TEILEN ZUWEISEN",
            "panelSub":"Feld auf \"Beibehalten\" lassen, um es zu \u00fcberspringen.",
            "maker":"Hersteller",
            "type":"Typ",
            "tag":"Tag",
            "moveCat":"In Kategorie verschieben",
            "keep":"Beibehalten",
            "none":"(keine)",
            "noneMaker":"(keine) \u2014 entfernt Hersteller",
            "noneType":"(keine) \u2014 entfernt Typ",
            "noneTag":"(keine) \u2014 entfernt Tag",
            "noneCat":"(keine) \u2014 entfernt Kategorie",
            "custom":"Benutzerdefiniert\u2026",
            "newMaker":"Neuen Hersteller eingeben\u2026",
            "catNote":"Die Teile erscheinen in dieser Kategorie in Horizons Liste und Suche. Das Spiel platziert sie aus ihrer eigenen Kategorie.",
            "willChange":"\u00c4ndert sich:",
            "noChanges":"Noch keine Felder ge\u00e4ndert.",
            "staySame":"Bleiben unver\u00e4ndert:",
            "selectPrompt":"Links ein oder mehrere Teile ausw\u00e4hlen.",
            "cancel":"ABBRECHEN",
            "applyN":"AUF {n} TEILE ANWENDEN",
            "saved":"{n} Teile gespeichert.",
            "keyToggle":"UMSCHALTEN",
            "keyApply":"ANWENDEN",
            "keyCancel":"ABBRECHEN"
         },
         "fr":{
            "title":"AFFECTATION LOT",
            "subtitle":"D\u00e9finir Fabricant, Type, Tag et Cat\u00e9gorie pour plusieurs pi\u00e8ces",
            "scope":"PORT\u00c9E",
            "scopeTab":"CAT\u00c9GORIE",
            "scopeFiltered":"FILTRE / RECHERCHE",
            "scopeAll":"TOUTES",
            "allCats":"TOUTES CAT\u00c9GORIES",
            "tabPrefix":"CAT\u00c9GORIE",
            "scopeTag":"TAG",
            "tagPrefix":"TAG",
            "noTags":"Aucune pi\u00e8ce n'a encore de tag.",
            "filterPill":"Filtre",
            "filterFind":"Recherche",
            "filterHint":"Filtrer les pi\u00e8ces...",
            "selectAll":"TOUT S\u00c9L.",
            "clear":"EFFACER",
            "selected":"S\u00c9LECTIONN\u00c9ES",
            "colSelect":"CHOIX",
            "colPart":"PI\u00c8CE",
            "colCurrent":"FABRICANT \u00B7 TYPE \u00B7 TAG",
            "unassigned":"Non assign\u00e9",
            "empty":"Aucune pi\u00e8ce dans cette vue.",
            "panelTitle":"ASSIGNER \u00c0 {n} PI\u00c8CES",
            "panelSub":"Laissez un champ sur \"Conserver\" pour l'ignorer.",
            "maker":"Fabricant",
            "type":"Type",
            "tag":"Tag",
            "moveCat":"D\u00e9placer vers cat\u00e9gorie",
            "keep":"Conserver",
            "none":"(aucun)",
            "noneMaker":"(aucun) \u2014 efface le fabricant",
            "noneType":"(aucun) \u2014 efface le type",
            "noneTag":"(aucun) \u2014 efface le tag",
            "noneCat":"(aucun) \u2014 efface la cat\u00e9gorie",
            "custom":"Personnalis\u00e9\u2026",
            "newMaker":"Nouveau fabricant\u2026",
            "catNote":"Les pi\u00e8ces s'affichent dans cette cat\u00e9gorie dans la liste et la recherche Horizon. Le jeu les place depuis leur cat\u00e9gorie d'origine.",
            "willChange":"Modifications :",
            "noChanges":"Aucun champ modifi\u00e9.",
            "staySame":"Restent inchang\u00e9s :",
            "selectPrompt":"S\u00e9lectionnez des pi\u00e8ces \u00e0 gauche.",
            "cancel":"ANNULER",
            "applyN":"APPLIQUER \u00c0 {n} PI\u00c8CES",
            "saved":"{n} pi\u00e8ces enregistr\u00e9es.",
            "keyToggle":"BASCULER",
            "keyApply":"APPLIQUER",
            "keyCancel":"ANNULER"
         },
         "it":{
            "title":"ASSEGNA IN BLOCCO",
            "subtitle":"Imposta Produttore, Tipo, Tag e Categoria per pi\u00f9 parti",
            "scope":"AMBITO",
            "scopeTab":"CATEGORIA",
            "scopeFiltered":"FILTRO / CERCA",
            "scopeAll":"TUTTE",
            "allCats":"TUTTE LE CATEGORIE",
            "tabPrefix":"CATEGORIA",
            "scopeTag":"TAG",
            "tagPrefix":"TAG",
            "noTags":"Nessuna parte ha ancora un tag.",
            "filterPill":"Filtro",
            "filterFind":"Cerca",
            "filterHint":"Filtra parti...",
            "selectAll":"SELEZ. TUTTO",
            "clear":"PULISCI",
            "selected":"SELEZIONATE",
            "colSelect":"SEL.",
            "colPart":"PARTE",
            "colCurrent":"PRODUTTORE \u00B7 TIPO \u00B7 TAG",
            "unassigned":"Non assegnato",
            "empty":"Nessuna parte in questa vista.",
            "panelTitle":"ASSEGNA A {n} PARTI",
            "panelSub":"Lascia un campo su \"Mantieni\" per saltarlo.",
            "maker":"Produttore",
            "type":"Tipo",
            "tag":"Tag",
            "moveCat":"Sposta in categoria",
            "keep":"Mantieni",
            "none":"(nessuno)",
            "noneMaker":"(nessuno) \u2014 cancella produttore",
            "noneType":"(nessuno) \u2014 cancella tipo",
            "noneTag":"(nessuno) \u2014 cancella tag",
            "noneCat":"(nessuno) \u2014 cancella categoria",
            "custom":"Personalizzato\u2026",
            "newMaker":"Nuovo produttore\u2026",
            "catNote":"Le parti si spostano in questa categoria nella lista e ricerca Horizon. Il gioco le posiziona dalla loro categoria.",
            "willChange":"Cambier\u00e0:",
            "noChanges":"Nessun campo da modificare.",
            "staySame":"Restano invariati:",
            "selectPrompt":"Seleziona una o pi\u00f9 parti a sinistra.",
            "cancel":"ANNULLA",
            "applyN":"APPLICA A {n} PARTI",
            "saved":"{n} parti salvate.",
            "keyToggle":"ATTIVA",
            "keyApply":"APPLICA",
            "keyCancel":"ANNULLA"
         },
         "es":{
            "title":"ASIGNACI\u00d3N MASIVA",
            "subtitle":"Define Fabricante, Tipo, Etiqueta y Categor\u00eda para varias piezas",
            "scope":"ALCANCE",
            "scopeTab":"CATEGOR\u00cdA",
            "scopeFiltered":"FILTRO / BUSCAR",
            "scopeAll":"TODAS",
            "allCats":"TODAS LAS CATEGOR\u00cdAS",
            "tabPrefix":"CATEGOR\u00cdA",
            "scopeTag":"ETIQUETA",
            "tagPrefix":"ETIQUETA",
            "noTags":"Ninguna pieza tiene etiqueta todav\u00eda.",
            "filterPill":"Filtro",
            "filterFind":"Buscar",
            "filterHint":"Filtrar piezas...",
            "selectAll":"SELEC. TODO",
            "clear":"LIMPIAR",
            "selected":"SELECCIONADAS",
            "colSelect":"SEL.",
            "colPart":"PIEZA",
            "colCurrent":"FABRICANTE \u00B7 TIPO \u00B7 ETIQUETA",
            "unassigned":"Sin asignar",
            "empty":"No hay piezas en esta vista.",
            "panelTitle":"ASIGNAR A {n} PIEZAS",
            "panelSub":"Deja un campo en \"Conservar\" para omitirlo.",
            "maker":"Fabricante",
            "type":"Tipo",
            "tag":"Etiqueta",
            "moveCat":"Mover a categor\u00eda",
            "keep":"Conservar",
            "none":"(ninguno)",
            "noneMaker":"(ninguno) \u2014 borra el fabricante",
            "noneType":"(ninguno) \u2014 borra el tipo",
            "noneTag":"(ninguno) \u2014 borra la etiqueta",
            "noneCat":"(ninguno) \u2014 borra la categor\u00eda",
            "custom":"Personalizado\u2026",
            "newMaker":"Nuevo fabricante\u2026",
            "catNote":"Las piezas se mueven a esta categor\u00eda en la lista y b\u00fasqueda de Horizon. El juego las coloca desde su propia categor\u00eda.",
            "willChange":"Cambiar\u00e1:",
            "noChanges":"Ning\u00fan campo marcado para cambiar.",
            "staySame":"Se mantienen igual:",
            "selectPrompt":"Selecciona una o m\u00e1s piezas a la izquierda.",
            "cancel":"CANCELAR",
            "applyN":"APLICAR A {n} PIEZAS",
            "saved":"{n} piezas guardadas.",
            "keyToggle":"ALTERNAR",
            "keyApply":"APLICAR",
            "keyCancel":"CANCELAR"
         },
         "es-mx":{
            "title":"ASIGNACI\u00d3N MASIVA",
            "subtitle":"Define Fabricante, Tipo, Etiqueta y Categor\u00eda para varias piezas",
            "scope":"ALCANCE",
            "scopeTab":"CATEGOR\u00cdA",
            "scopeFiltered":"FILTRO / BUSCAR",
            "scopeAll":"TODAS",
            "allCats":"TODAS LAS CATEGOR\u00cdAS",
            "tabPrefix":"CATEGOR\u00cdA",
            "scopeTag":"ETIQUETA",
            "tagPrefix":"ETIQUETA",
            "noTags":"Ninguna pieza tiene etiqueta todav\u00eda.",
            "filterPill":"Filtro",
            "filterFind":"Buscar",
            "filterHint":"Filtrar piezas...",
            "selectAll":"SELEC. TODO",
            "clear":"LIMPIAR",
            "selected":"SELECCIONADAS",
            "colSelect":"SEL.",
            "colPart":"PIEZA",
            "colCurrent":"FABRICANTE \u00B7 TIPO \u00B7 ETIQUETA",
            "unassigned":"Sin asignar",
            "empty":"No hay piezas en esta vista.",
            "panelTitle":"ASIGNAR A {n} PIEZAS",
            "panelSub":"Deja un campo en \"Conservar\" para omitirlo.",
            "maker":"Fabricante",
            "type":"Tipo",
            "tag":"Etiqueta",
            "moveCat":"Mover a categor\u00eda",
            "keep":"Conservar",
            "none":"(ninguno)",
            "noneMaker":"(ninguno) \u2014 borra el fabricante",
            "noneType":"(ninguno) \u2014 borra el tipo",
            "noneTag":"(ninguno) \u2014 borra la etiqueta",
            "noneCat":"(ninguno) \u2014 borra la categor\u00eda",
            "custom":"Personalizado\u2026",
            "newMaker":"Nuevo fabricante\u2026",
            "catNote":"Las piezas se mueven a esta categor\u00eda en la lista y b\u00fasqueda de Horizon. El juego las coloca desde su propia categor\u00eda.",
            "willChange":"Cambiar\u00e1:",
            "noChanges":"Ning\u00fan campo marcado para cambiar.",
            "staySame":"Se mantienen igual:",
            "selectPrompt":"Selecciona una o m\u00e1s piezas a la izquierda.",
            "cancel":"CANCELAR",
            "applyN":"APLICAR A {n} PIEZAS",
            "saved":"{n} piezas guardadas.",
            "keyToggle":"ALTERNAR",
            "keyApply":"APLICAR",
            "keyCancel":"CANCELAR"
         },
         "ja":{
            "title":"\u4e00\u62ec\u5272\u308a\u5f53\u3066",
            "subtitle":"\u8907\u6570\u306e\u30d1\u30fc\u30c4\u306b\u30e1\u30fc\u30ab\u30fc\u30fb\u30bf\u30a4\u30d7\u30fb\u30bf\u30b0\u30fb\u30ab\u30c6\u30b4\u30ea\u3092\u307e\u3068\u3081\u3066\u8a2d\u5b9a",
            "scope":"\u7bc4\u56f2",
            "scopeTab":"\u30ab\u30c6\u30b4\u30ea",
            "scopeFiltered":"\u30d5\u30a3\u30eb\u30bf / \u691c\u7d22",
            "scopeAll":"\u3059\u3079\u3066",
            "allCats":"\u3059\u3079\u3066\u306e\u30ab\u30c6\u30b4\u30ea",
            "tabPrefix":"\u30ab\u30c6\u30b4\u30ea",
            "scopeTag":"\u30bf\u30b0",
            "tagPrefix":"\u30bf\u30b0",
            "noTags":"\u30bf\u30b0\u306e\u3042\u308b\u30d1\u30fc\u30c4\u306f\u307e\u3060\u3042\u308a\u307e\u305b\u3093\u3002",
            "filterPill":"\u30d5\u30a3\u30eb\u30bf",
            "filterFind":"\u691c\u7d22",
            "filterHint":"\u30d1\u30fc\u30c4\u3092\u7d5e\u308a\u8fbc\u307f...",
            "selectAll":"\u3059\u3079\u3066\u9078\u629e",
            "clear":"\u30af\u30ea\u30a2",
            "selected":"\u4ef6\u9078\u629e",
            "colSelect":"\u9078\u629e",
            "colPart":"\u30d1\u30fc\u30c4",
            "colCurrent":"\u73fe\u5728\u306e\u30e1\u30fc\u30ab\u30fc \u00B7 \u30bf\u30a4\u30d7 \u00B7 \u30bf\u30b0",
            "unassigned":"\u672a\u8a2d\u5b9a",
            "empty":"\u8a72\u5f53\u3059\u308b\u30d1\u30fc\u30c4\u304c\u3042\u308a\u307e\u305b\u3093\u3002",
            "panelTitle":"\u9078\u629e\u4e2d\u306e {n} \u4ef6\u306b\u5272\u308a\u5f53\u3066",
            "panelSub":"\u300c\u73fe\u5728\u306e\u307e\u307e\u300d\u306e\u9805\u76ee\u306f\u5909\u66f4\u3055\u308c\u307e\u305b\u3093\u3002",
            "maker":"\u30e1\u30fc\u30ab\u30fc",
            "type":"\u30bf\u30a4\u30d7",
            "tag":"\u30bf\u30b0",
            "moveCat":"\u30ab\u30c6\u30b4\u30ea\u79fb\u52d5",
            "keep":"\u73fe\u5728\u306e\u307e\u307e",
            "none":"(\u306a\u3057)",
            "noneMaker":"(\u306a\u3057) \u2014 \u30e1\u30fc\u30ab\u30fc\u3092\u30af\u30ea\u30a2",
            "noneType":"(\u306a\u3057) \u2014 \u30bf\u30a4\u30d7\u3092\u30af\u30ea\u30a2",
            "noneTag":"(\u306a\u3057) \u2014 \u30bf\u30b0\u3092\u30af\u30ea\u30a2",
            "noneCat":"(\u306a\u3057) \u2014 \u30ab\u30c6\u30b4\u30ea\u3092\u30af\u30ea\u30a2",
            "custom":"\u30ab\u30b9\u30bf\u30e0\u2026",
            "newMaker":"\u65b0\u3057\u3044\u30e1\u30fc\u30ab\u30fc\u3092\u5165\u529b\u2026",
            "catNote":"\u30d1\u30fc\u30c4\u306fHorizon\u306e\u4e00\u89a7\u3068\u691c\u7d22\u3067\u3053\u306e\u30ab\u30c6\u30b4\u30ea\u306b\u79fb\u52d5\u3057\u307e\u3059\u3002\u30b2\u30fc\u30e0\u306f\u5143\u306e\u30ab\u30c6\u30b4\u30ea\u304b\u3089\u914d\u7f6e\u3057\u307e\u3059\u3002",
            "willChange":"\u5909\u66f4\u5185\u5bb9:",
            "noChanges":"\u5909\u66f4\u3059\u308b\u9805\u76ee\u304c\u3042\u308a\u307e\u305b\u3093\u3002",
            "staySame":"\u5909\u66f4\u3057\u306a\u3044\u9805\u76ee:",
            "selectPrompt":"\u5de6\u304b\u30891\u4ef6\u4ee5\u4e0a\u9078\u629e\u3057\u3066\u304f\u3060\u3055\u3044\u3002",
            "cancel":"\u30ad\u30e3\u30f3\u30bb\u30eb",
            "applyN":"{n} \u4ef6\u306b\u9069\u7528",
            "saved":"{n} \u4ef6\u3092\u4fdd\u5b58\u3057\u307e\u3057\u305f\u3002",
            "keyToggle":"\u5207\u66ff",
            "keyApply":"\u9069\u7528",
            "keyCancel":"\u30ad\u30e3\u30f3\u30bb\u30eb"
         },
         "pl":{
            "title":"PRZYPISZ ZBIORCZO",
            "subtitle":"Ustaw Producenta, Typ, Tag i Kategori\u0119 dla wielu cz\u0119\u015bci",
            "scope":"ZAKRES",
            "scopeTab":"KATEGORIA",
            "scopeFiltered":"FILTR / SZUKAJ",
            "scopeAll":"WSZYSTKIE",
            "allCats":"WSZYSTKIE KATEGORIE",
            "tabPrefix":"KATEGORIA",
            "scopeTag":"TAG",
            "tagPrefix":"TAG",
            "noTags":"\u017badna cz\u0119\u015b\u0107 nie ma jeszcze tagu.",
            "filterPill":"Filtr",
            "filterFind":"Szukaj",
            "filterHint":"Filtruj cz\u0119\u015bci...",
            "selectAll":"ZAZN. WSZ.",
            "clear":"WYCZY\u015a\u0106",
            "selected":"WYBRANO",
            "colSelect":"WYB\u00d3R",
            "colPart":"CZ\u0118\u015a\u0106",
            "colCurrent":"PRODUCENT \u00B7 TYP \u00B7 TAG",
            "unassigned":"Nieprzypisane",
            "empty":"Brak cz\u0119\u015bci w tym widoku.",
            "panelTitle":"PRZYPISZ DO {n} CZ\u0118\u015aCI",
            "panelSub":"Zostaw \"Zachowaj\", aby pomin\u0105\u0107 pole.",
            "maker":"Producent",
            "type":"Typ",
            "tag":"Tag",
            "moveCat":"Przenie\u015b do kategorii",
            "keep":"Zachowaj",
            "none":"(brak)",
            "noneMaker":"(brak) \u2014 czy\u015bci producenta",
            "noneType":"(brak) \u2014 czy\u015bci typ",
            "noneTag":"(brak) \u2014 czy\u015bci tag",
            "noneCat":"(brak) \u2014 czy\u015bci kategori\u0119",
            "custom":"W\u0142asny\u2026",
            "newMaker":"Nowy producent\u2026",
            "catNote":"Cz\u0119\u015bci przenosz\u0105 si\u0119 do tej kategorii na li\u015bcie i w wyszukiwarce Horizon. Gra umieszcza je z ich w\u0142asnej kategorii.",
            "willChange":"Zmiany:",
            "noChanges":"Brak p\u00f3l do zmiany.",
            "staySame":"Bez zmian:",
            "selectPrompt":"Wybierz cz\u0119\u015bci po lewej.",
            "cancel":"ANULUJ",
            "applyN":"ZASTOSUJ DO {n} CZ\u0118\u015aCI",
            "saved":"Zapisano {n} cz\u0119\u015bci.",
            "keyToggle":"PRZE\u0141\u0104CZ",
            "keyApply":"ZASTOSUJ",
            "keyCancel":"ANULUJ"
         },
         "pt-br":{
            "title":"ATRIBUIR EM LOTE",
            "subtitle":"Defina Fabricante, Tipo, Tag e Categoria para v\u00e1rias pe\u00e7as",
            "scope":"ESCOPO",
            "scopeTab":"CATEGORIA",
            "scopeFiltered":"FILTRO / BUSCA",
            "scopeAll":"TODAS",
            "allCats":"TODAS AS CATEGORIAS",
            "tabPrefix":"CATEGORIA",
            "scopeTag":"TAG",
            "tagPrefix":"TAG",
            "noTags":"Nenhuma pe\u00e7a tem tag ainda.",
            "filterPill":"Filtro",
            "filterFind":"Busca",
            "filterHint":"Filtrar pe\u00e7as...",
            "selectAll":"SELEC. TUDO",
            "clear":"LIMPAR",
            "selected":"SELECIONADAS",
            "colSelect":"SEL.",
            "colPart":"PE\u00c7A",
            "colCurrent":"FABRICANTE \u00B7 TIPO \u00B7 TAG",
            "unassigned":"Sem atribui\u00e7\u00e3o",
            "empty":"Nenhuma pe\u00e7a nesta vis\u00e3o.",
            "panelTitle":"ATRIBUIR A {n} PE\u00c7AS",
            "panelSub":"Deixe um campo em \"Manter\" para ignor\u00e1-lo.",
            "maker":"Fabricante",
            "type":"Tipo",
            "tag":"Tag",
            "moveCat":"Mover para categoria",
            "keep":"Manter",
            "none":"(nenhum)",
            "noneMaker":"(nenhum) \u2014 limpa fabricante",
            "noneType":"(nenhum) \u2014 limpa tipo",
            "noneTag":"(nenhum) \u2014 limpa tag",
            "noneCat":"(nenhum) \u2014 limpa categoria",
            "custom":"Personalizado\u2026",
            "newMaker":"Novo fabricante\u2026",
            "catNote":"As pe\u00e7as v\u00e3o para esta categoria na lista e busca do Horizon. O jogo as coloca pela categoria original.",
            "willChange":"Vai mudar:",
            "noChanges":"Nenhum campo alterado.",
            "staySame":"Permanecem iguais:",
            "selectPrompt":"Selecione uma ou mais pe\u00e7as \u00e0 esquerda.",
            "cancel":"CANCELAR",
            "applyN":"APLICAR A {n} PE\u00c7AS",
            "saved":"{n} pe\u00e7as salvas.",
            "keyToggle":"ALTERNAR",
            "keyApply":"APLICAR",
            "keyCancel":"CANCELAR"
         },
         "zh-cn":{
            "title":"\u6279\u91cf\u5206\u914d",
            "subtitle":"\u4e00\u6b21\u4e3a\u591a\u4e2a\u90e8\u4ef6\u8bbe\u7f6e\u5236\u9020\u5546\u3001\u7c7b\u578b\u3001\u6807\u7b7e\u548c\u5206\u7c7b",
            "scope":"\u8303\u56f4",
            "scopeTab":"\u5206\u7c7b",
            "scopeFiltered":"\u7b5b\u9009 / \u641c\u7d22",
            "scopeAll":"\u5168\u90e8",
            "allCats":"\u6240\u6709\u5206\u7c7b",
            "tabPrefix":"\u5206\u7c7b",
            "scopeTag":"\u6807\u7b7e",
            "tagPrefix":"\u6807\u7b7e",
            "noTags":"\u5c1a\u65e0\u90e8\u4ef6\u8bbe\u7f6e\u6807\u7b7e\u3002",
            "filterPill":"\u7b5b\u9009",
            "filterFind":"\u641c\u7d22",
            "filterHint":"\u7b5b\u9009\u90e8\u4ef6...",
            "selectAll":"\u5168\u9009",
            "clear":"\u6e05\u7a7a",
            "selected":"\u5df2\u9009",
            "colSelect":"\u9009\u62e9",
            "colPart":"\u90e8\u4ef6",
            "colCurrent":"\u5f53\u524d\u5236\u9020\u5546 \u00B7 \u7c7b\u578b \u00B7 \u6807\u7b7e",
            "unassigned":"\u672a\u5206\u914d",
            "empty":"\u5f53\u524d\u89c6\u56fe\u6ca1\u6709\u90e8\u4ef6\u3002",
            "panelTitle":"\u5206\u914d\u5230 {n} \u4e2a\u5df2\u9009\u90e8\u4ef6",
            "panelSub":"\u4fdd\u6301\u201c\u4fdd\u6301\u73b0\u6709\u201d\u7684\u5b57\u6bb5\u5c06\u88ab\u8df3\u8fc7\u3002",
            "maker":"\u5236\u9020\u5546",
            "type":"\u7c7b\u578b",
            "tag":"\u6807\u7b7e",
            "moveCat":"\u79fb\u52a8\u5230\u5206\u7c7b",
            "keep":"\u4fdd\u6301\u73b0\u6709",
            "none":"(\u65e0)",
            "noneMaker":"(\u65e0) \u2014 \u6e05\u9664\u5236\u9020\u5546",
            "noneType":"(\u65e0) \u2014 \u6e05\u9664\u7c7b\u578b",
            "noneTag":"(\u65e0) \u2014 \u6e05\u9664\u6807\u7b7e",
            "noneCat":"(\u65e0) \u2014 \u6e05\u9664\u5206\u7c7b",
            "custom":"\u81ea\u5b9a\u4e49\u2026",
            "newMaker":"\u8f93\u5165\u65b0\u5236\u9020\u5546\u2026",
            "catNote":"\u90e8\u4ef6\u5c06\u5728 Horizon \u5217\u8868\u548c\u641c\u7d22\u4e2d\u79fb\u5230\u6b64\u5206\u7c7b\u3002\u6e38\u620f\u4ecd\u4ece\u539f\u5206\u7c7b\u653e\u7f6e\u5b83\u4eec\u3002",
            "willChange":"\u5c06\u66f4\u6539:",
            "noChanges":"\u5c1a\u672a\u8bbe\u7f6e\u8981\u66f4\u6539\u7684\u5b57\u6bb5\u3002",
            "staySame":"\u4fdd\u6301\u4e0d\u53d8:",
            "selectPrompt":"\u8bf7\u5728\u5de6\u4fa7\u9009\u62e9\u4e00\u4e2a\u6216\u591a\u4e2a\u90e8\u4ef6\u3002",
            "cancel":"\u53d6\u6d88",
            "applyN":"\u5e94\u7528\u5230 {n} \u4e2a\u90e8\u4ef6",
            "saved":"\u5df2\u4fdd\u5b58 {n} \u4e2a\u90e8\u4ef6\u3002",
            "keyToggle":"\u5207\u6362",
            "keyApply":"\u5e94\u7528",
            "keyCancel":"\u53d6\u6d88"
         }
      };

      internal static function mapLang(param1:String):String
      {
         var code:String = param1 == null ? "" : String(param1).toLowerCase();
         if(code == "jp") { return "ja"; }
         if(code == "pt" || code == "ptbr" || code == "pt_br") { return "pt-br"; }
         if(code == "zh" || code == "zhhans" || code == "zh_cn" || code == "zh-hans") { return "zh-cn"; }
         if(code == "esmx" || code == "latam" || code == "es_mx") { return "es-mx"; }
         return BULK_WORDS[code] != null ? code : "en";
      }

      internal static function phrase(param1:String, param2:String):String
      {
         var table:Object = BULK_WORDS[mapLang(param1)];
         if(table == null) { table = BULK_WORDS["en"]; }
         var text:String = table[param2] != null ? String(table[param2]) : "";
         if(text.length == 0 && BULK_WORDS["en"][param2] != null) { text = String(BULK_WORDS["en"][param2]); }
         return text;
      }

      private var hsb:HorizonShipBuilder;
      private var lang:String = "";
      private var scope:String = "tab";
      private var activeTab:String = "";
      // The tag chosen in the TAG scope ("" until the scope is first opened).
      private var activeTag:String = "";
      private var rows:Array;
      private var checks:Object;
      private var search:String = "";
      private var searchOn:Boolean = false;
      // Dropdown states: "keep" | "none" | "value"
      private var makerMode:String = "keep";
      private var makerVal:String = "";
      private var typeMode:String = "keep";
      private var typeVal:String = "";
      private var tagMode:String = "keep";
      private var tagVal:String = "";
      private var catMode:String = "keep";
      private var catVal:String = "";
      private var rowAt:int = 0;
      private var scroll:int = 0;
      // Rows the list showed on the last paint, and whether the next paint moves
      // the view to the focused row (false right after a mouse-wheel scroll).
      private var visRows:int = POOL;
      private var followFocus:Boolean = true;
      private var saveNote:String = "";
      private var winW:Number = 1040;
      private var winH:Number = 650;
      private var dropBox:Object = {};

      // Pooled display objects created once in ensureChrome().
      private var ready:Boolean = false;
      private var pool:Array;
      private var brandF:TextField;
      private var titleF:TextField;
      private var subF:TextField;
      private var closeF:TextField;
      private var scopeLblF:TextField;
      private var scopeTabF:TextField;
      private var scopeFiltF:TextField;
      private var scopeAllF:TextField;
      private var scopeTagF:TextField;
      private var tabDropF:TextField;
      private var searchF:TextField;
      private var selAllF:TextField;
      private var clearF:TextField;
      private var badgeF:TextField;
      private var colLeftF:TextField;
      private var colRightF:TextField;
      private var emptyF:TextField;
      private var panelTitleF:TextField;
      private var panelSubF:TextField;
      private var fieldLblF:Array;
      private var fieldValF:Array;
      private var catNoteF:TextField;
      private var preview1F:TextField;
      private var preview2F:TextField;
      private var saveNoteF:TextField;
      private var keyHintsF:TextField;
      private var cancelF:TextField;
      private var applyF:TextField;

      public function HsbBulk(param1:HsbKit, param2:HorizonShipBuilder)
      {
         super(param1,"HsbBulk");
         this.hsb = param2;
         this.checks = {};
         if(param2 != null && param2.browser != null)
         {
            this.activeTab = param2.browser.viewName != null ? String(param2.browser.viewName()) : "";
         }
         this.rows = this.loadRows();
         this.lightDismiss = false;
         this.modal = true;
      }

      // Purpose: open Bulk Assign from the Settings top bar.
      // Inputs: kit and the builder. Outputs: the modal built and opened on the next
      //    settle frame (HorizonShipBuilder.later).
      // Author: Moragar. Last modified: 2026-12-19.
      internal static function open(param1:HsbKit, param2:HorizonShipBuilder):void
      {
         param2.later(function():void
         {
            var box:HsbBulk = new HsbBulk(param1,param2);
            box.paint();
            param2.openPop(box);
         });
      }

      private function playerLang():String
      {
         if(this.lang.length > 0) { return this.lang; }
         var raw:String = "";
         try { raw = String(Capabilities.language); }
         catch(e:Error) { raw = ""; }
         this.lang = mapLang(raw);
         return this.lang;
      }

      private function tr(param1:String):String
      {
         return phrase(this.playerLang(),param1);
      }

      private function trN(param1:String, param2:int):String
      {
         return this.tr(param1).split("{n}").join(String(param2));
      }

      private function loadRows():Array
      {
         if(this.hsb == null || this.hsb.browser == null) { return []; }
         if(this.hsb.browser.bulkRows != null)
         {
            if(this.scope == "tag")
            {
               var tg:String = this.tagShown();
               this.activeTag = tg;
               return tg.length > 0 ? this.hsb.browser.bulkRows("tag",tg) : [];
            }
            return this.hsb.browser.bulkRows(this.scope,this.activeTab);
         }
         return this.hsb.browser.partRows();
      }

      private function tabList():Array
      {
         if(this.hsb != null && this.hsb.browser != null && this.hsb.browser.bulkTabs != null)
         {
            return this.hsb.browser.bulkTabs();
         }
         return this.activeTab.length > 0 ? [{"name":this.activeTab,"count":this.rows.length}] : [];
      }

      // Tags used across all categories, with part counts: [{name, count}].
      // Asked when the window paints or the tag menu opens, never per frame.
      private function tagList():Array
      {
         if(this.hsb != null && this.hsb.browser != null && this.hsb.browser.bulkTags != null)
         {
            var got:Array = this.hsb.browser.bulkTags();
            return got != null ? got : [];
         }
         return [];
      }

      // The tag the TAG scope lists: the chosen one while it is still used, else the first.
      private function tagShown():String
      {
         var tags:Array = this.tagList();
         var i:int = 0;
         while(i < tags.length)
         {
            if(String(tags[i].name) == this.activeTag) { return this.activeTag; }
            i++;
         }
         return tags.length > 0 ? String(tags[0].name) : "";
      }

      private function tagCountFor(param1:String):int
      {
         var tags:Array = this.tagList();
         var i:int = 0;
         while(i < tags.length)
         {
            if(String(tags[i].name) == param1) { return int(tags[i].count); }
            i++;
         }
         return 0;
      }

      // True while a pill or Find text is active in the Parts Window. A browser
      // without the helper counts as active, so the scope stays usable.
      private function filterOn():Boolean
      {
         if(this.hsb == null || this.hsb.browser == null || this.hsb.browser.hasBulkFilter == null) { return true; }
         return this.hsb.browser.hasBulkFilter() == true;
      }

      private function filterLabel():String
      {
         if(this.hsb == null || this.hsb.browser == null || this.hsb.browser.bulkFilterLabel == null) { return ""; }
         var got:String = String(this.hsb.browser.bulkFilterLabel());
         return got != null ? got : "";
      }

      private function tabCountFor(param1:String):int
      {
         var tabs:Array = this.tabList();
         var i:int = 0;
         while(i < tabs.length)
         {
            if(String(tabs[i].name) == param1) { return int(tabs[i].count); }
            i++;
         }
         return this.rows.length;
      }

      private function shown():Array
      {
         var out:Array = [];
         var want:String = this.search.toLowerCase();
         var i:int = 0;
         while(i < this.rows.length)
         {
            var r:Object = this.rows[i];
            var cat:String = r.category != null ? String(r.category) : "";
            var sub:String = r.subtype != null ? String(r.subtype) : "";
            var blob:String = (String(r.name) + " " + String(r.maker) + " " + String(r.partType) + " " + sub + " " + cat).toLowerCase();
            if(want.length == 0 || blob.indexOf(want) >= 0) { out.push(r); }
            i++;
         }
         return out;
      }

      private function selectedCount():int
      {
         var n:int = 0;
         var i:int = 0;
         while(i < this.rows.length)
         {
            if(this.checks[String(this.rows[i].id)] == true) { n++; }
            i++;
         }
         return n;
      }

      private function hasFieldChanges():Boolean
      {
         return this.makerMode != "keep" || this.typeMode != "keep" || this.tagMode != "keep" || this.catMode != "keep";
      }

      private function ensureChrome():void
      {
         if(this.ready) { return; }
         var k:HsbKit = this.kit;
         this.brandF = k.text(16,HsbKit.TEXT,true,2.0);
         this.titleF = k.text(16,k.accent,true,1.8);
         this.subF = k.text(13,HsbKit.MUTED);
         this.closeF = k.text(14,HsbKit.LABEL,true);
         this.scopeLblF = k.text(13,HsbKit.MUTED,true,1.0);
         this.scopeTabF = k.text(13,HsbKit.TEXT,true,0.6);
         this.scopeFiltF = k.text(13,HsbKit.TEXT,true,0.6);
         this.scopeAllF = k.text(13,HsbKit.TEXT,true,0.6);
         this.scopeTagF = k.text(13,HsbKit.TEXT,true,0.6);
         this.tabDropF = k.text(13,HsbKit.TEXT);
         this.searchF = k.text(13,HsbKit.TEXT);
         this.selAllF = k.text(13,HsbKit.TEXT,true,0.6);
         this.clearF = k.text(13,HsbKit.TEXT,true,0.6);
         this.badgeF = k.text(13,HsbKit.INK_ON_ACCENT,true,0.6);
         this.colLeftF = k.text(13,HsbKit.MUTED,true,0.8);
         this.colRightF = k.text(13,HsbKit.MUTED,true,0.8,"right");
         this.emptyF = k.text(13,HsbKit.MUTED);
         this.panelTitleF = k.text(14,k.accent,true,1.0);
         this.panelSubF = k.text(13,HsbKit.MUTED);
         this.catNoteF = k.text(13,HsbKit.MUTED);
         this.catNoteF.multiline = true;
         this.catNoteF.wordWrap = true;
         this.preview1F = k.text(13,HsbKit.TEXT);
         this.preview1F.multiline = true;
         this.preview1F.wordWrap = true;
         this.preview2F = k.text(13,HsbKit.MUTED);
         this.preview2F.multiline = true;
         this.preview2F.wordWrap = true;
         this.saveNoteF = k.text(13,k.accent,true);
         this.keyHintsF = k.text(13,HsbKit.MUTED);
         this.cancelF = k.text(13,HsbKit.TEXT,true,1.0);
         this.applyF = k.text(13,HsbKit.INK_ON_ACCENT,true,1.0);
         var singles:Array = [this.brandF,this.titleF,this.subF,this.closeF,this.scopeLblF,this.scopeTabF,this.scopeFiltF,this.scopeAllF,this.scopeTagF,this.tabDropF,this.searchF,this.selAllF,this.clearF,this.badgeF,this.colLeftF,this.colRightF,this.emptyF,this.panelTitleF,this.panelSubF,this.catNoteF,this.preview1F,this.preview2F,this.saveNoteF,this.keyHintsF,this.cancelF,this.applyF];
         var s:int = 0;
         while(s < singles.length) { this.addChild(singles[s] as TextField); s++; }
         this.fieldLblF = [];
         this.fieldValF = [];
         var f:int = 0;
         while(f < 4)
         {
            var fl:TextField = k.text(13,HsbKit.LABEL);
            var fv:TextField = k.text(13,HsbKit.TEXT);
            this.addChild(fl);
            this.addChild(fv);
            this.fieldLblF.push(fl);
            this.fieldValF.push(fv);
            f++;
         }
         this.pool = [];
         var i:int = 0;
         while(i < POOL)
         {
            var clip:Sprite = new Sprite();
            clip.mouseEnabled = false;
            var nameF:TextField = k.text(13,HsbKit.TEXT);
            var makerF:TextField = k.text(13,HsbKit.LABEL);
            var typeF:TextField = k.text(13,HsbKit.LABEL);
            var tagF:TextField = k.text(13,k.accent);
            clip.addChild(nameF);
            clip.addChild(makerF);
            clip.addChild(typeF);
            clip.addChild(tagF);
            this.addChild(clip);
            this.pool.push({"clip":clip,"name":nameF,"maker":makerF,"type":typeF,"tag":tagF});
            i++;
         }
         this.ready = true;
      }

      private function fitWindow():void
      {
         var view:Object = this.hsb != null ? this.hsb.viewRect() : {"width":1920,"height":1080};
         var sx:Number = this.scaleX != 0 ? Math.abs(this.scaleX) : 1;
         var sy:Number = this.scaleY != 0 ? Math.abs(this.scaleY) : 1;
         var maxW:Number = Number(view.width) / sx - 40;
         var maxH:Number = Number(view.height) / sy - 40;
         this.winW = Math.round(Math.min(1080,Math.max(880,Math.min(1040,maxW))));
         if(this.winW > maxW && maxW > 640) { this.winW = Math.round(maxW); }
         this.winH = Math.round(Math.min(680,Math.max(580,Math.min(650,maxH))));
         if(this.winH > maxH && maxH > 480) { this.winH = Math.round(maxH); }
      }

      private function setTone(param1:TextField, param2:uint):void
      {
         param1.textColor = param2;
      }

      private function fieldShown(param1:String, param2:String, param3:String):String
      {
         if(param1 == "keep") { return this.tr("keep"); }
         if(param1 == "none") { return this.tr("none"); }
         return param2.length > 0 ? param2 : param3;
      }

      private function drawToggle(param1:Graphics, param2:Number, param3:Number, param4:Boolean):void
      {
         var k:HsbKit = this.kit;
         var col:uint = param4 ? k.accent : 0x3C4A54;
         k.fill(param1,param2,param3,36,20,10,col,1);
         var kx:Number = param4 ? param2 + 19 : param2 + 3;
         k.fill(param1,kx,param3 + 3,14,14,7,param4 ? HsbKit.INK_ON_ACCENT : 0xD8E2E8,1);
      }

      override internal function paint():void
      {
         this.kit.flat = true;
         try { this.paintAll(); }
         finally { this.kit.flat = false; }
      }

      private function paintAll():void
      {
         this.ensureChrome();
         this.fitWindow();
         this.gfx.clear();
         this.graphics.clear();
         this.hits = [];
         this.dropBox = {};
         var k:HsbKit = this.kit;
         var g:Graphics = this.gfx;
         var w:Number = this.winW;
         var h:Number = this.winH;
         var pad:Number = 18;
         k.fill(g,0,0,w,h,10,HsbKit.FILL,0.97);
         k.outline(g,0,0,w,h,10,k.accent,0.45,1);

         // Header bar
         k.hline(g,0,52,w,HsbKit.TEXT,0.1);
         k.put(this.brandF,"HORIZON UI \u00B7");
         k.fit(this.brandF);
         this.brandF.x = pad;
         this.brandF.y = (52 - this.brandF.height) / 2;
         k.put(this.titleF,this.tr("title"));
         k.fit(this.titleF);
         this.setTone(this.titleF,k.accent);
         this.titleF.x = this.brandF.x + this.brandF.width + 8;
         this.titleF.y = (52 - this.titleF.height) / 2;
         var closeX:Number = w - pad - 28;
         k.fill(g,closeX,12,28,28,6,HsbKit.TEXT,0.05);
         k.outline(g,closeX,12,28,28,6,HsbKit.TEXT,0.18,1);
         k.put(this.closeF,"X");
         k.fit(this.closeF);
         this.closeF.x = closeX + (28 - this.closeF.width) / 2;
         this.closeF.y = 12 + (28 - this.closeF.height) / 2;
         this.hit(closeX,12,28,28,"cancel");
         var subX:Number = this.titleF.x + this.titleF.width + 14;
         var subRoom:Number = closeX - 12 - subX;
         if(subRoom > 60)
         {
            this.subF.visible = true;
            k.put(this.subF,this.tr("subtitle"));
            k.fit(this.subF,subRoom);
            this.subF.x = subX;
            this.subF.y = (52 - this.subF.height) / 2;
         }
         else { this.subF.visible = false; }

         // Toolbar measurement (1 row if everything fits cleanly, else 2 neat rows)
         var selN:int = this.selectedCount();
         k.put(this.scopeLblF,this.tr("scope"));
         k.fit(this.scopeLblF);
         k.put(this.scopeTabF,this.tr("scopeTab"));
         k.fit(this.scopeTabF);
         k.put(this.scopeFiltF,this.tr("scopeFiltered"));
         k.fit(this.scopeFiltF);
         k.put(this.scopeAllF,this.tr("scopeAll"));
         k.fit(this.scopeAllF);
         k.put(this.scopeTagF,this.tr("scopeTag"));
         k.fit(this.scopeTagF);
         var tabShownName:String = this.activeTab.length > 0 ? this.activeTab : this.tr("scopeTab");
         var tagsUsed:Array = this.tagList();
         var hasTags:Boolean = tagsUsed.length > 0;
         var filtOn:Boolean = this.filterOn();
         if(this.scope == "filtered" && !filtOn) { this.scope = "tab"; this.rows = this.loadRows(); }
         if(this.scope == "tag" && !hasTags) { this.scope = "tab"; this.rows = this.loadRows(); }
         var tagShownName:String = this.scope == "tag" ? this.tagShown() : "";
         // The scope dropdown shows the category while CATEGORY is active and the tag
         // while TAG is active. Its chevron is drawn (chevD), not a font glyph.
         var dropShown:Boolean = this.scope == "tab" || this.scope == "tag";
         var tabLabel:String = this.scope == "tag" ? this.tr("tagPrefix") + "  " + tagShownName + " (" + this.tagCountFor(tagShownName) + ")" : this.tr("tabPrefix") + "  " + tabShownName + " (" + this.tabCountFor(this.activeTab) + ")";
         k.put(this.tabDropF,tabLabel);
         k.fit(this.tabDropF);
         k.put(this.selAllF,this.tr("selectAll"));
         k.fit(this.selAllF);
         k.put(this.clearF,this.tr("clear"));
         k.fit(this.clearF);
         k.put(this.badgeF,selN + " " + this.tr("selected"));
         k.fit(this.badgeF);

         var pTabW:Number = Math.ceil(this.scopeTabF.width + 18);
         var pFiltW:Number = Math.ceil(this.scopeFiltF.width + 18);
         var pAllW:Number = Math.ceil(this.scopeAllF.width + 18);
         var pTagW:Number = Math.ceil(this.scopeTagF.width + 18);
         var chevRoom:Number = 26;
         var tDropW:Number = dropShown ? Math.min(230,Math.ceil(this.tabDropF.width + 12 + chevRoom)) : 0;
         var sAllW:Number = Math.ceil(this.selAllF.width + 18);
         var clrW:Number = Math.ceil(this.clearF.width + 18);
         var bdgW:Number = Math.ceil(this.badgeF.width + 22);
         var minSearchW:Number = 130;
         var availBar:Number = w - pad * 2;
         var scopeGroupW:Number = Math.ceil(this.scopeLblF.width) + 8 + pTabW + 4 + pTagW + 4 + pFiltW + 4 + pAllW + (dropShown ? 8 + tDropW : 0);
         var rightGroupW:Number = minSearchW + 8 + sAllW + 6 + clrW + 10 + bdgW;
         var twoRows:Boolean = scopeGroupW + 8 + rightGroupW > availBar;

         var barY:Number = 62;
         var barH:Number = 30;
         var cx:Number = pad;
         this.scopeLblF.x = cx;
         this.scopeLblF.y = barY + (barH - this.scopeLblF.height) / 2;
         cx += Math.ceil(this.scopeLblF.width) + 8;

         // Scope pills
         var scopeDefs:Array = [
            {"id":"tab","f":this.scopeTabF,"w":pTabW,"on":true},
            {"id":"tag","f":this.scopeTagF,"w":pTagW,"on":hasTags},
            {"id":"filtered","f":this.scopeFiltF,"w":pFiltW,"on":filtOn},
            {"id":"all","f":this.scopeAllF,"w":pAllW,"on":true}
         ];
         var si:int = 0;
         while(si < scopeDefs.length)
         {
            var sd:Object = scopeDefs[si];
            var sAct:Boolean = this.scope == String(sd.id);
            var sOn:Boolean = sd.on == true;
            var sw:Number = Number(sd.w);
            var sf:TextField = sd.f as TextField;
            k.fill(g,cx,barY,sw,barH,6,sAct ? k.accent : HsbKit.TEXT,sAct ? 0.16 : (sOn ? 0.04 : 0.02));
            k.outline(g,cx,barY,sw,barH,6,sAct ? k.accent : HsbKit.TEXT,sAct ? 0.7 : (sOn ? 0.16 : 0.08),1);
            this.setTone(sf,sAct ? k.accent : (sOn ? HsbKit.LABEL : HsbKit.MUTED));
            sf.alpha = sOn ? 1 : 0.45;
            sf.x = cx + (sw - sf.width) / 2;
            sf.y = barY + (barH - sf.height) / 2;
            // A disabled scope (no tag used yet, or no pill or Find active) takes no click.
            if(sOn) { this.hit(cx,barY,sw,barH,"scope",String(sd.id)); }
            cx += sw + 4;
            si++;
         }
         cx += 4;

         // CATEGORY or TAG dropdown pill
         var tdW:Number = 0;
         this.tabDropF.visible = dropShown;
         if(dropShown)
         {
            var tabMaxW:Number = twoRows ? Math.max(100,w - pad - bdgW - 10 - cx) : tDropW;
            tdW = Math.min(tDropW,tabMaxW);
            k.fit(this.tabDropF,Math.max(50,tdW - 10 - chevRoom));
            k.fill(g,cx,barY,tdW,barH,6,HsbKit.FIELD,1);
            k.outline(g,cx,barY,tdW,barH,6,k.accent,0.45,1);
            this.tabDropF.x = cx + 10;
            this.tabDropF.y = barY + (barH - this.tabDropF.height) / 2;
            k.icon(g,"chevD",cx + tdW - chevRoom + 4,barY + (barH - 14) / 2,14,HsbKit.LABEL,1);
            this.hit(cx,barY,tdW,barH,"tabdrop");
            this.dropBox["tabdrop"] = {"x":cx,"y":barY + barH + 4,"w":tdW};
         }

         // N SELECTED badge (always right-aligned on row 1)
         var bdgX:Number = w - pad - bdgW;
         k.fill(g,bdgX,barY,bdgW,barH,15,selN > 0 ? k.accent : HsbKit.TEXT,selN > 0 ? 1 : 0.06);
         if(selN == 0) { k.outline(g,bdgX,barY,bdgW,barH,15,HsbKit.TEXT,0.2,1); }
         this.setTone(this.badgeF,selN > 0 ? HsbKit.INK_ON_ACCENT : HsbKit.MUTED);
         this.badgeF.x = bdgX + (bdgW - this.badgeF.width) / 2;
         this.badgeF.y = barY + (barH - this.badgeF.height) / 2;

         // Search + SELECT ALL + CLEAR
         var sBarY:Number = twoRows ? barY + barH + 8 : barY;
         var sBarX:Number = twoRows ? pad : cx + tdW + (dropShown ? 8 : 0);
         var sBarEnd:Number = twoRows ? w - pad : bdgX - 10;
         var clrX:Number = sBarEnd - clrW;
         var sAllX:Number = clrX - 6 - sAllW;
         var srchW:Number = Math.max(90,sAllX - 8 - sBarX);

         k.fill(g,sBarX,sBarY,srchW,barH,6,HsbKit.FIELD,1);
         k.outline(g,sBarX,sBarY,srchW,barH,6,this.searchOn ? k.accent : HsbKit.TEXT,this.searchOn ? 0.75 : 0.22,1);
         var hasSearch:Boolean = this.search.length > 0;
         var clearS:Number = 18;
         var srchShown:String = hasSearch ? (this.searchOn ? this.search + "|" : this.search) : this.tr("filterHint");
         k.put(this.searchF,srchShown);
         k.fit(this.searchF,Math.max(40,srchW - (hasSearch ? 18 + clearS + 4 : 18)));
         this.setTone(this.searchF,hasSearch ? HsbKit.TEXT : HsbKit.MUTED);
         this.searchF.x = sBarX + 10;
         this.searchF.y = sBarY + (barH - this.searchF.height) / 2;
         this.hit(sBarX,sBarY,srchW,barH,"search");
         // Clear (x) inside the filter field while it holds text, matching HsbBrowser's Find clear.
         if(hasSearch)
         {
            var clx:Number = sBarX + srchW - 6 - clearS;
            var cly:Number = sBarY + (barH - clearS) / 2;
            k.fill(g,clx,cly,clearS,clearS,clearS / 2,0x1A2128,1);
            k.outline(g,clx,cly,clearS,clearS,clearS / 2,HsbKit.EDGE_HI,1);
            k.icon(g,"x",clx + (clearS - 10) / 2,cly + (clearS - 10) / 2,10,HsbKit.TEXT,1);
            this.hit(clx - 2,sBarY,clearS + 4,barH,"searchclear");
         }

         k.fill(g,sAllX,sBarY,sAllW,barH,6,HsbKit.TEXT,0.05);
         k.outline(g,sAllX,sBarY,sAllW,barH,6,HsbKit.TEXT,0.2,1);
         this.selAllF.x = sAllX + (sAllW - this.selAllF.width) / 2;
         this.selAllF.y = sBarY + (barH - this.selAllF.height) / 2;
         this.hit(sAllX,sBarY,sAllW,barH,"all");

         k.fill(g,clrX,sBarY,clrW,barH,6,HsbKit.TEXT,0.05);
         k.outline(g,clrX,sBarY,clrW,barH,6,HsbKit.TEXT,0.2,1);
         this.clearF.x = clrX + (clrW - this.clearF.width) / 2;
         this.clearF.y = sBarY + (barH - this.clearF.height) / 2;
         this.hit(clrX,sBarY,clrW,barH,"none");

         var bodyY:Number = sBarY + barH + 14;
         var footH:Number = 54;
         var bodyH:Number = h - bodyY - footH - 8;
         var gap:Number = 16;
         var leftW:Number = Math.round((w - pad * 2 - gap) * 0.58);
         var rightX:Number = pad + leftW + gap;
         var rightW:Number = w - pad - rightX;

         // Left column: part list with Horizon teal toggle switches
         var list:Array = this.shown();
         var visRows:int = Math.min(POOL,Math.max(4,Math.floor((bodyH - 28) / ROW)));
         if(this.rowAt >= list.length) { this.rowAt = list.length > 0 ? list.length - 1 : 0; }
         // Only a focus change (keys, a click, a new list) pulls the view to the
         // focused row. A mouse-wheel paint leaves the view where the wheel put it.
         if(this.followFocus)
         {
            if(this.rowAt < this.scroll) { this.scroll = this.rowAt; }
            if(this.rowAt >= this.scroll + visRows) { this.scroll = this.rowAt - visRows + 1; }
         }
         this.followFocus = true;
         this.visRows = visRows;
         if(this.scroll < 0) { this.scroll = 0; }
         var maxScroll:int = list.length > visRows ? list.length - visRows : 0;
         if(this.scroll > maxScroll) { this.scroll = maxScroll; }

         var scopeTitle:String = this.tr("tabPrefix") + ": " + tabShownName.toUpperCase();
         if(this.scope == "all") { scopeTitle = this.tr("allCats"); }
         else if(this.scope == "tag") { scopeTitle = this.tr("tagPrefix") + ": " + tagShownName.toUpperCase(); }
         else if(this.scope == "filtered")
         {
            var fl2:String = this.filterLabel();
            scopeTitle = this.tr("scopeFiltered") + (fl2.length > 0 ? ": " + fl2 : "");
         }
         k.put(this.colRightF,this.tr("colCurrent"));
         k.fit(this.colRightF,leftW * 0.44);
         k.put(this.colLeftF,this.tr("colSelect") + "   " + this.tr("colPart") + " \u00B7 " + scopeTitle);
         k.fit(this.colLeftF,Math.max(leftW * 0.55,leftW - 12 - this.colRightF.width - 10));
         this.colLeftF.x = pad + 4;
         this.colLeftF.y = bodyY;
         this.colRightF.x = pad + leftW - this.colRightF.width - 8;
         this.colRightF.y = bodyY;
         k.hline(g,pad,bodyY + 22,leftW,HsbKit.TEXT,0.1);

         var listTop:Number = bodyY + 28;
         var hasScroll:Boolean = list.length > visRows;
         var rowW:Number = hasScroll ? leftW - 10 : leftW;
         var i:int = 0;
         while(i < POOL)
         {
            var slot:Object = this.pool[i];
            var clip:Sprite = slot.clip as Sprite;
            var at:int = this.scroll + i;
            if(i >= visRows || at >= list.length)
            {
               clip.visible = false;
            }
            else
            {
               var r:Object = list[at];
               var ry:Number = listTop + i * ROW;
               var on:Boolean = this.checks[String(r.id)] == true;
               var foc:Boolean = at == this.rowAt;
               clip.visible = true;
               clip.x = pad;
               clip.y = ry;
               if(on || foc)
               {
                  k.fill(g,pad,ry,rowW,ROW - 3,6,on ? k.accent : HsbKit.TEXT,on ? 0.11 : 0.05);
                  k.outline(g,pad,ry,rowW,ROW - 3,6,on ? k.accent : HsbKit.TEXT,on ? 0.42 : 0.14,1);
               }
               else
               {
                  k.fill(g,pad,ry,rowW,ROW - 3,6,HsbKit.ROW,0.55);
               }
               this.drawToggle(g,pad + 8,ry + (ROW - 3 - 20) / 2,on);

               var mk:String = r.maker != null ? String(r.maker) : "";
               var tp:String = r.partType != null ? String(r.partType) : "";
               var tg:String = r.subtype != null ? String(r.subtype) : "";
               var isUnassigned:Boolean = (mk.length == 0 || mk == "Unsorted") && tp.length == 0 && tg.length == 0;
               var nameF:TextField = slot.name as TextField;
               var makerF:TextField = slot.maker as TextField;
               var typeF:TextField = slot.type as TextField;
               var tagF:TextField = slot.tag as TextField;
               var pillRight:Number = rowW - 8;
               if(isUnassigned)
               {
                  makerF.visible = false;
                  typeF.visible = false;
                  tagF.visible = true;
                  k.put(tagF,this.tr("unassigned"));
                  k.fit(tagF,120);
                  this.setTone(tagF,HsbKit.MUTED);
                  var uw:Number = Math.ceil(tagF.width + 14);
                  pillRight -= uw;
                  k.fill(g,pad + pillRight,ry + 4,uw,ROW - 11,10,HsbKit.TEXT,0.05);
                  k.outline(g,pad + pillRight,ry + 4,uw,ROW - 11,10,HsbKit.TEXT,0.14,1);
                  tagF.x = pillRight + 7;
                  tagF.y = (ROW - 3 - tagF.height) / 2;
               }
               else
               {
                  if(tg.length > 0)
                  {
                     tagF.visible = true;
                     k.put(tagF,tg);
                     k.fit(tagF,96);
                     this.setTone(tagF,k.accent);
                     var tgw:Number = Math.ceil(tagF.width + 14);
                     pillRight -= tgw;
                     k.fill(g,pad + pillRight,ry + 4,tgw,ROW - 11,10,k.accent,0.14);
                     k.outline(g,pad + pillRight,ry + 4,tgw,ROW - 11,10,k.accent,0.45,1);
                     tagF.x = pillRight + 7;
                     tagF.y = (ROW - 3 - tagF.height) / 2;
                     pillRight -= 4;
                  }
                  else { tagF.visible = false; }
                  if(tp.length > 0)
                  {
                     typeF.visible = true;
                     k.put(typeF,tp);
                     k.fit(typeF,86);
                     this.setTone(typeF,HsbKit.LABEL);
                     var tpw:Number = Math.ceil(typeF.width + 12);
                     pillRight -= tpw;
                     k.fill(g,pad + pillRight,ry + 4,tpw,ROW - 11,10,HsbKit.TEXT,0.06);
                     typeF.x = pillRight + 6;
                     typeF.y = (ROW - 3 - typeF.height) / 2;
                     pillRight -= 4;
                  }
                  else { typeF.visible = false; }
                  if(mk.length > 0 && mk != "Unsorted")
                  {
                     makerF.visible = true;
                     k.put(makerF,mk);
                     k.fit(makerF,104);
                     this.setTone(makerF,HsbKit.LABEL);
                     var mkw:Number = Math.ceil(makerF.width + 12);
                     pillRight -= mkw;
                     k.fill(g,pad + pillRight,ry + 4,mkw,ROW - 11,10,HsbKit.TEXT,0.06);
                     makerF.x = pillRight + 6;
                     makerF.y = (ROW - 3 - makerF.height) / 2;
                     pillRight -= 6;
                  }
                  else { makerF.visible = false; }
               }
               var nameMaxW:Number = Math.max(80,pillRight - 56);
               k.put(nameF,String(r.name));
               k.fit(nameF,nameMaxW);
               this.setTone(nameF,on ? HsbKit.TEXT : HsbKit.LABEL);
               nameF.x = 54;
               nameF.y = (ROW - 3 - nameF.height) / 2;
               this.hit(pad,ry,rowW,ROW - 3,"row",at);
            }
            i++;
         }
         if(list.length == 0)
         {
            this.emptyF.visible = true;
            k.put(this.emptyF,this.scope == "tag" && this.tagList().length == 0 ? this.tr("noTags") : this.tr("empty"));
            k.fit(this.emptyF,leftW - 24);
            this.emptyF.x = pad + 12;
            this.emptyF.y = listTop + 16;
         }
         else { this.emptyF.visible = false; }
         if(hasScroll)
         {
            var sbX:Number = pad + leftW - 5;
            var sbH:Number = visRows * ROW - 3;
            k.fill(g,sbX,listTop,4,sbH,2,HsbKit.TEXT,0.08);
            var thumbH:Number = Math.max(24,sbH * (visRows / list.length));
            var thumbY:Number = listTop + (maxScroll > 0 ? (sbH - thumbH) * (this.scroll / maxScroll) : 0);
            k.fill(g,sbX,thumbY,4,thumbH,2,k.accent,0.55);
         }

         // Right column: Assign panel
         k.fill(g,rightX,bodyY,rightW,bodyH,8,0x0E151C,0.92);
         k.outline(g,rightX,bodyY,rightW,bodyH,8,HsbKit.TEXT,0.14,1);
         var rx:Number = rightX + 16;
         var rw:Number = rightW - 32;
         var ry2:Number = bodyY + 14;
         k.put(this.panelTitleF,this.trN("panelTitle",selN));
         k.fit(this.panelTitleF,rw);
         this.setTone(this.panelTitleF,k.accent);
         this.panelTitleF.x = rx;
         this.panelTitleF.y = ry2;
         ry2 += Math.ceil(this.panelTitleF.height) + 2;
         k.put(this.panelSubF,this.tr("panelSub"));
         k.fit(this.panelSubF,rw);
         this.panelSubF.x = rx;
         this.panelSubF.y = ry2;
         ry2 += Math.ceil(this.panelSubF.height) + 16;

         var dropDefs:Array = [
            {"id":"maker","lbl":this.tr("maker"),"mode":this.makerMode,"val":this.fieldShown(this.makerMode,this.makerVal,this.tr("none"))},
            {"id":"type","lbl":this.tr("type"),"mode":this.typeMode,"val":this.fieldShown(this.typeMode,this.typeVal,this.tr("none"))},
            {"id":"tag","lbl":this.tr("tag"),"mode":this.tagMode,"val":this.fieldShown(this.tagMode,this.tagVal,this.tr("none"))},
            {"id":"category","lbl":this.tr("moveCat"),"mode":this.catMode,"val":this.fieldShown(this.catMode,this.catVal,this.tr("none"))}
         ];
         var lblW:Number = Math.min(138,Math.round(rw * 0.36));
         var boxX:Number = rx + lblW + 10;
         var boxW:Number = rw - lblW - 10;
         var d:int = 0;
         while(d < 4)
         {
            var dd:Object = dropDefs[d];
            var fl:TextField = this.fieldLblF[d] as TextField;
            var fv:TextField = this.fieldValF[d] as TextField;
            var changed:Boolean = String(dd.mode) != "keep";
            k.put(fl,String(dd.lbl));
            k.fit(fl,lblW);
            fl.x = rx;
            fl.y = ry2 + (32 - fl.height) / 2;
            k.fill(g,boxX,ry2,boxW,32,6,HsbKit.FIELD,1);
            k.outline(g,boxX,ry2,boxW,32,6,changed ? k.accent : HsbKit.TEXT,changed ? 0.65 : 0.22,1);
            k.put(fv,String(dd.val));
            k.fit(fv,Math.max(40,boxW - 10 - 26));
            k.icon(g,"chevD",boxX + boxW - 22,ry2 + (32 - 14) / 2,14,changed ? k.accent : HsbKit.LABEL,1);
            this.setTone(fv,changed ? k.accent : HsbKit.MUTED);
            fv.x = boxX + 10;
            fv.y = ry2 + (32 - fv.height) / 2;
            this.hit(boxX,ry2,boxW,32,String(dd.id));
            this.dropBox[String(dd.id)] = {"x":boxX,"y":ry2 + 34,"w":boxW};
            ry2 += 42;
            d++;
         }

         // Category helper note
         // The note wraps inside the dropdown width. Its field is only one line tall
         // by default, so its height follows the wrapped text.
         k.put(this.catNoteF,this.tr("catNote"));
         this.catNoteF.width = boxW;
         this.catNoteF.height = Math.ceil(this.catNoteF.textHeight) + 6;
         this.catNoteF.x = boxX;
         this.catNoteF.y = ry2 - 4;
         ry2 += Math.ceil(this.catNoteF.height) + 12;

         // Live "Will change:" preview summary
         var chParts:Array = [];
         var keepParts:Array = [];
         if(this.makerMode != "keep") { chParts.push(this.tr("maker") + " -> " + this.fieldShown(this.makerMode,this.makerVal,this.tr("none"))); }
         else { keepParts.push(this.tr("maker")); }
         if(this.typeMode != "keep") { chParts.push(this.tr("type") + " -> " + this.fieldShown(this.typeMode,this.typeVal,this.tr("none"))); }
         else { keepParts.push(this.tr("type")); }
         if(this.tagMode != "keep") { chParts.push(this.tr("tag") + " -> " + this.fieldShown(this.tagMode,this.tagVal,this.tr("none"))); }
         else { keepParts.push(this.tr("tag")); }
         if(this.catMode != "keep") { chParts.push(this.tr("moveCat") + " -> " + this.fieldShown(this.catMode,this.catVal,this.tr("none"))); }
         else { keepParts.push(this.tr("moveCat")); }

         var prevTop:Number = Math.max(ry2,bodyY + bodyH - 86);
         k.hline(g,rx,prevTop - 8,rw,HsbKit.TEXT,0.1);
         var line1:String = chParts.length > 0 ? this.tr("willChange") + " " + chParts.join(" \u00B7 ") : this.tr("noChanges");
         k.put(this.preview1F,line1);
         this.preview1F.width = rw;
         this.setTone(this.preview1F,chParts.length > 0 ? k.accent : HsbKit.MUTED);
         this.preview1F.x = rx;
         this.preview1F.y = prevTop;
         var line2:String = selN == 0 ? this.tr("selectPrompt") : (keepParts.length > 0 ? this.tr("staySame") + " " + keepParts.join(", ") : "");
         k.put(this.preview2F,line2);
         this.preview2F.width = rw;
         this.preview2F.x = rx;
         this.preview2F.y = prevTop + Math.ceil(this.preview1F.textHeight) + 6;

         if(this.saveNote.length > 0)
         {
            this.saveNoteF.visible = true;
            k.put(this.saveNoteF,this.saveNote);
            k.fit(this.saveNoteF,rw);
            this.saveNoteF.x = rx;
            this.saveNoteF.y = bodyY + bodyH - this.saveNoteF.height - 6;
         }
         else { this.saveNoteF.visible = false; }

         // Footer bar
         var footY:Number = h - footH;
         k.hline(g,0,footY,w,HsbKit.TEXT,0.1);
         k.put(this.keyHintsF,"SPACE " + this.tr("keyToggle") + "   ENTER " + this.tr("keyApply") + "   ESC " + this.tr("keyCancel"));
         k.fit(this.keyHintsF,Math.max(120,w * 0.48));
         this.keyHintsF.x = pad;
         this.keyHintsF.y = footY + (footH - this.keyHintsF.height) / 2;

         var canApply:Boolean = selN > 0 && this.hasFieldChanges();
         k.put(this.applyF,this.trN("applyN",selN));
         k.fit(this.applyF);
         var appW:Number = Math.max(150,Math.ceil(this.applyF.width + 32));
         var appX:Number = w - pad - appW;
         var btnY:Number = footY + (footH - 34) / 2;
         k.fill(g,appX,btnY,appW,34,6,canApply ? k.accent : HsbKit.TEXT,canApply ? 1 : 0.08);
         if(!canApply) { k.outline(g,appX,btnY,appW,34,6,HsbKit.TEXT,0.18,1); }
         this.setTone(this.applyF,canApply ? HsbKit.INK_ON_ACCENT : HsbKit.MUTED);
         this.applyF.x = appX + (appW - this.applyF.width) / 2;
         this.applyF.y = btnY + (34 - this.applyF.height) / 2;
         this.hit(appX,btnY,appW,34,"apply");

         k.put(this.cancelF,this.tr("cancel"));
         k.fit(this.cancelF);
         var canW:Number = Math.max(96,Math.ceil(this.cancelF.width + 28));
         var canX:Number = appX - 10 - canW;
         k.fill(g,canX,btnY,canW,34,6,HsbKit.TEXT,0.05);
         k.outline(g,canX,btnY,canW,34,6,HsbKit.TEXT,0.22,1);
         this.cancelF.x = canX + (canW - this.cancelF.width) / 2;
         this.cancelF.y = btnY + (34 - this.cancelF.height) / 2;
         this.hit(canX,btnY,canW,34,"cancel");

         this.boxW = w;
         this.boxH = h;
      }

      private function anchorMenu(param1:HsbDialog, param2:String):void
      {
         var b:Object = this.dropBox[param2];
         if(b != null)
         {
            param1.anchorX = this.x + Number(b.x);
            param1.anchorY = this.y + Number(b.y);
         }
         else
         {
            param1.anchorX = this.x + 80;
            param1.anchorY = this.y + 100;
         }
      }

      // Purpose: tag menu of the TAG scope: every tag used across categories, with
      //    its part count. Picking one lists every part with that tag.
      // Dependencies: tagList, HsbDialog.menuLater.
      // Author: Moragar. Last modified: 2026-12-20.
      private function openTagScopeMenu():void
      {
         var tags:Array = this.tagList();
         if(tags.length == 0) { return; }
         var cur:String = this.tagShown();
         var items:Array = [];
         var i:int = 0;
         while(i < tags.length)
         {
            var nm:String = String(tags[i].name);
            items.push({"label":nm + " (" + int(tags[i].count) + ")","id":"tagscope","data":nm,"on":nm == cur});
            i++;
         }
         var self:HsbBulk = this;
         HsbDialog.menuLater(this.kit,this.hsb,this.tr("tagPrefix"),items,function(param1:String, param2:*):void
         {
            self.scope = "tag";
            self.activeTag = String(param2);
            self.scroll = 0;
            self.rowAt = 0;
            self.saveNote = "";
            self.rows = self.loadRows();
            self.paint();
         },function(param9:HsbDialog):void
         {
            self.anchorMenu(param9,"tabdrop");
         });
      }

      private function openTabMenu():void
      {
         var tabs:Array = this.tabList();
         if(tabs.length == 0) { return; }
         var items:Array = [];
         var i:int = 0;
         while(i < tabs.length)
         {
            var nm:String = String(tabs[i].name);
            items.push({"label":nm + " (" + int(tabs[i].count) + ")","id":"tab","data":nm,"on":this.scope == "tab" && nm == this.activeTab});
            i++;
         }
         var self:HsbBulk = this;
         HsbDialog.menuLater(this.kit,this.hsb,this.tr("tabPrefix"),items,function(param1:String, param2:*):void
         {
            self.scope = "tab";
            self.activeTab = String(param2);
            self.scroll = 0;
            self.rowAt = 0;
            self.saveNote = "";
            self.rows = self.loadRows();
            self.paint();
         },function(param9:HsbDialog):void
         {
            self.anchorMenu(param9,"tabdrop");
         });
      }

      private function openMakerMenu():void
      {
         var makers:Array = HsbAssign.allMakers(this.hsb);
         var items:Array = [
            {"label":this.tr("keep"),"id":"keep","data":"","on":this.makerMode == "keep"},
            {"label":this.tr("noneMaker"),"id":"none","data":"","on":this.makerMode == "none"},
            {"label":this.tr("newMaker"),"id":"newmaker","data":"","accent":true}
         ];
         var i:int = 0;
         while(i < makers.length)
         {
            if(i == HsbAssign.MAKERS.length) { items.push({"label":"YOUR MAKERS","id":"label","dim":true}); }
            var mk:String = String(makers[i]);
            items.push({"label":mk,"id":"maker","data":mk,"on":this.makerMode == "value" && this.makerVal == mk});
            i++;
         }
         var self:HsbBulk = this;
         HsbDialog.menuLater(this.kit,this.hsb,this.tr("maker").toUpperCase(),items,function(param1:String, param2:*):void
         {
            if(param1 == "keep") { self.makerMode = "keep"; self.makerVal = ""; self.paint(); return; }
            if(param1 == "none") { self.makerMode = "none"; self.makerVal = ""; self.paint(); return; }
            if(param1 == "newmaker")
            {
               if(self.hsb.browser == null) { return; }
               HsbDialog.askName(self.kit,self.hsb,"New maker",function(param3:String):void
               {
                  var stored:String = self.hsb.browser.addMaker(param3);
                  if(stored.length > 0)
                  {
                     self.makerMode = "value";
                     self.makerVal = stored;
                  }
                  self.paint();
               },"",HorizonShipBuilder.MAKER_NAME_CAP,true);
               return;
            }
            self.makerMode = "value";
            self.makerVal = String(param2);
            self.paint();
         },function(param9:HsbDialog):void
         {
            self.anchorMenu(param9,"maker");
         });
      }

      private function openTypeMenu():void
      {
         var items:Array = [
            {"label":this.tr("keep"),"id":"keep","data":"","on":this.typeMode == "keep"},
            {"label":this.tr("noneType"),"id":"none","data":"","on":this.typeMode == "none"}
         ];
         var i:int = 0;
         while(i < HsbAssign.TYPES.length)
         {
            var tp:String = String(HsbAssign.TYPES[i]);
            items.push({"label":tp,"id":"type","data":tp,"on":this.typeMode == "value" && this.typeVal == tp});
            i++;
         }
         var self:HsbBulk = this;
         HsbDialog.menuLater(this.kit,this.hsb,this.tr("type").toUpperCase(),items,function(param1:String, param2:*):void
         {
            if(param1 == "keep") { self.typeMode = "keep"; self.typeVal = ""; }
            else if(param1 == "none") { self.typeMode = "none"; self.typeVal = ""; }
            else { self.typeMode = "value"; self.typeVal = String(param2); }
            self.paint();
         },function(param9:HsbDialog):void
         {
            self.anchorMenu(param9,"type");
         });
      }

      private function openTagMenu():void
      {
         var names:Array = this.hsb != null && this.hsb.browser != null && this.hsb.browser.tagNames != null ? this.hsb.browser.tagNames() : [];
         var items:Array = [
            {"label":this.tr("keep"),"id":"keep","data":"","on":this.tagMode == "keep"},
            {"label":this.tr("noneTag"),"id":"none","data":"","on":this.tagMode == "none"}
         ];
         var i:int = 0;
         while(i < names.length)
         {
            var tg:String = String(names[i]);
            items.push({"label":tg,"id":"tag","data":tg,"on":this.tagMode == "value" && this.tagVal == tg});
            i++;
         }
         items.push({"label":this.tr("custom"),"id":"custom","data":"","accent":true});
         var self:HsbBulk = this;
         HsbDialog.menuLater(this.kit,this.hsb,this.tr("tag").toUpperCase(),items,function(param1:String, param2:*):void
         {
            if(param1 == "keep") { self.tagMode = "keep"; self.tagVal = ""; self.paint(); return; }
            if(param1 == "none") { self.tagMode = "none"; self.tagVal = ""; self.paint(); return; }
            if(param1 == "custom")
            {
               HsbDialog.askName(self.kit,self.hsb,self.tr("tag"),function(param3:String):void
               {
                  var clean:String = HsbPillModel.trim(param3);
                  if(clean.length > 0)
                  {
                     self.tagMode = "value";
                     self.tagVal = clean;
                  }
                  self.paint();
               },self.tagMode == "value" ? self.tagVal : "",HorizonShipBuilder.MAKER_NAME_CAP,true);
               return;
            }
            self.tagMode = "value";
            self.tagVal = String(param2);
            self.paint();
         },function(param9:HsbDialog):void
         {
            self.anchorMenu(param9,"tag");
         });
      }

      // Purpose: category menu of game tabs and custom categories, no count cap.
      // Dependencies: HsbDialog.menuLater, HsbBrowser.categoryChoices.
      // Author: Moragar. Last modified: 2026-12-19.
      private function openCategoryMenu():void
      {
         var choices:Array = this.hsb != null && this.hsb.browser != null ? this.hsb.browser.categoryChoices() : [];
         var items:Array = [
            {"label":this.tr("keep"),"id":"keep","data":"","on":this.catMode == "keep"},
            {"label":this.tr("noneCat"),"id":"none","data":"","on":this.catMode == "none"}
         ];
         var i:int = 0;
         while(i < choices.length)
         {
            var nm:String = String(choices[i]);
            items.push({"label":nm,"id":"category","data":nm,"on":this.catMode == "value" && this.catVal == nm});
            i++;
         }
         items.push({"label":this.tr("custom"),"id":"custom","data":"","accent":true});
         var self:HsbBulk = this;
         HsbDialog.menuLater(this.kit,this.hsb,this.tr("moveCat").toUpperCase(),items,function(param1:String, param2:*):void
         {
            if(param1 == "keep") { self.catMode = "keep"; self.catVal = ""; self.paint(); return; }
            if(param1 == "none") { self.catMode = "none"; self.catVal = ""; self.paint(); return; }
            if(param1 == "custom")
            {
               HsbDialog.askName(self.kit,self.hsb,"New category",function(param3:String):void
               {
                  var clean:String = HsbPillModel.trim(param3);
                  if(clean.length > 0)
                  {
                     if(self.hsb.browser != null && self.hsb.browser.addCustom != null) { self.hsb.browser.addCustom(clean); }
                     self.catMode = "value";
                     self.catVal = clean;
                  }
                  self.paint();
               },self.catMode == "value" ? self.catVal : "",HorizonShipBuilder.MAKER_NAME_CAP,true);
               return;
            }
            self.catMode = "value";
            self.catVal = String(param2);
            self.paint();
         },function(param9:HsbDialog):void
         {
            self.anchorMenu(param9,"category");
         });
      }

      private function endSearch():void
      {
         if(!this.searchOn) { return; }
         this.searchOn = false;
         this.hsb.endText(this);
      }

      override internal function onAct(param1:String, param2:*):void
      {
         if(param1 == "cancel")
         {
            this.endSearch();
            this.hsb.closePop(this,false);
            return;
         }
         if(param1 == "search")
         {
            this.searchOn = true;
            this.hsb.beginText(this);
            this.paint();
            return;
         }
         this.endSearch();
         this.saveNote = "";
         if(param1 == "searchclear")
         {
            this.search = "";
            this.scroll = 0;
            this.rowAt = 0;
            this.paint();
            return;
         }
         if(param1 == "scope")
         {
            if(String(param2) == "filtered" && !this.filterOn()) { this.paint(); return; }
            if(String(param2) == "tag" && this.tagList().length == 0) { this.paint(); return; }
            this.scope = String(param2);
            this.scroll = 0;
            this.rowAt = 0;
            this.rows = this.loadRows();
            this.paint();
            return;
         }
         if(param1 == "tabdrop")
         {
            if(this.scope == "tag") { this.openTagScopeMenu(); }
            else { this.openTabMenu(); }
            return;
         }
         if(param1 == "all") { this.setAll(true); return; }
         if(param1 == "none") { this.clearAll(); return; }
         if(param1 == "row")
         {
            var list:Array = this.shown();
            var idx:int = int(param2);
            if(idx >= 0 && idx < list.length)
            {
               this.rowAt = idx;
               this.toggle(String(list[idx].id));
            }
            return;
         }
         if(param1 == "maker") { this.openMakerMenu(); return; }
         if(param1 == "type") { this.openTypeMenu(); return; }
         if(param1 == "tag") { this.openTagMenu(); return; }
         if(param1 == "category") { this.openCategoryMenu(); return; }
         if(param1 == "apply") { this.apply(); return; }
      }

      override internal function onKey(param1:String):Boolean
      {
         if(param1 == "cancel")
         {
            if(this.searchOn)
            {
               this.endSearch();
               this.paint();
               return true;
            }
            this.hsb.closePop(this,false);
            return true;
         }
         if(this.searchOn && (param1 == "bksp" || param1 == "del"))
         {
            if(this.search.length > 0) { this.search = this.search.substring(0,this.search.length - 1); }
            this.scroll = 0;
            this.rowAt = 0;
            this.paint();
            return true;
         }
         var list:Array = this.shown();
         if(param1 == "up")
         {
            if(list.length > 0 && this.rowAt > 0) { this.rowAt--; this.paint(); }
            return true;
         }
         if(param1 == "down")
         {
            if(list.length > 0 && this.rowAt < list.length - 1) { this.rowAt++; this.paint(); }
            return true;
         }
         if(param1 == "ok")
         {
            if(this.searchOn) { this.endSearch(); this.paint(); return true; }
            this.apply();
            return true;
         }
         return false;
      }

      override internal function onChar(param1:int):void
      {
         if(param1 == 32 && !this.searchOn)
         {
            var list:Array = this.shown();
            if(this.rowAt >= 0 && this.rowAt < list.length) { this.toggle(String(list[this.rowAt].id)); }
            return;
         }
         if(param1 < 32) { return; }
         var ch:String = String.fromCharCode(param1);
         if(!this.searchOn)
         {
            this.searchOn = true;
            this.hsb.beginText(this);
         }
         if(this.search.length < 48)
         {
            this.search += ch;
            this.scroll = 0;
            this.rowAt = 0;
         }
         this.paint();
      }

      // Purpose: scroll the part list with the mouse wheel.
      // Inputs: the wheel delta. Outputs: scroll moved, clamped to the rows that
      //    fit now (visRows from the last paint, not the pool size), and the
      //    focused row kept inside the visible rows so a later key step starts
      //    from what is on screen. The next paint does not pull the view back.
      // Dependencies: shown, visRows. Runs on a wheel event only.
      // Author: Moragar. Last modified: 2026-12-19.
      override internal function onWheel(param1:Number, param2:Number, param3:Number):void
      {
         var n:int = this.shown().length;
         var vis:int = this.visRows > 0 ? this.visRows : POOL;
         var maxScroll:int = n > vis ? n - vis : 0;
         this.scroll = HorizonShipBuilder.clampInt(this.scroll - int(param1),0,maxScroll);
         if(n > 0)
         {
            if(this.rowAt < this.scroll) { this.rowAt = this.scroll; }
            if(this.rowAt >= this.scroll + vis) { this.rowAt = Math.min(n - 1,this.scroll + vis - 1); }
         }
         this.followFocus = false;
         this.paint();
      }

      override internal function onClose(param1:Boolean):void
      {
         this.endSearch();
      }

      private function toggle(param1:String):void
      {
         if(this.checks[param1] == true) { delete this.checks[param1]; }
         else { this.checks[param1] = true; }
         this.paint();
      }

      private function setAll(param1:Boolean):void
      {
         var list:Array = this.shown();
         var i:int = 0;
         while(i < list.length)
         {
            var id:String = String(list[i].id);
            if(param1) { this.checks[id] = true; }
            else { delete this.checks[id]; }
            i++;
         }
         this.paint();
      }

      private function clearAll():void
      {
         this.checks = {};
         this.search = "";
         this.scroll = 0;
         this.rowAt = 0;
         this.endSearch();
         this.paint();
      }

      // Purpose: apply the changed fields to the selected rows.
      // Inputs: checks and the dropdown fields not on "keep".
      // Outputs: one saveAssign call, then the list refreshes. At most 512 rows.
      //    Each line is built by the browser (HsbBrowser.assignLine).
      // Author: Moragar. Last modified: 2026-12-19.
      private function apply():void
      {
         var flags:String = "";
         var maker:String = "";
         var type:String = "";
         var sub:String = "";
         var cat:String = "";
         if(this.makerMode != "keep")
         {
            // The plugin refuses an empty maker under M. "Unsorted" is its
            // placeholder for "no maker" (kNoMakerLabel), which every reader takes
            // as no maker, so Maker (none) stores the part as Unsorted.
            maker = this.makerMode == "none" ? "Unsorted" : this.makerVal;
            flags += "M";
         }
         if(this.typeMode != "keep")
         {
            type = this.typeMode == "none" ? "" : this.typeVal;
            flags += "T";
         }
         if(this.tagMode != "keep")
         {
            sub = this.tagMode == "none" ? "" : this.tagVal;
            flags += "S";
         }
         if(this.catMode != "keep")
         {
            cat = this.catMode == "none" ? "" : this.catVal;
            flags += "C";
         }
         if(flags.length == 0) { this.hsb.note("ASSIGN no change"); return; }
         if(this.hsb.browser == null) { this.hsb.note("ASSIGN failed"); return; }
         var lines:Array = [];
         var i:int = 0;
         var ticked:int = 0;
         while(i < this.rows.length)
         {
            var r:Object = this.rows[i];
            if(this.checks[String(r.id)] == true)
            {
               ticked++;
               if(lines.length < 512)
               {
                  var sentMaker:String = maker;
                  if(flags.indexOf("M") < 0)
                  {
                     var current:String = String(r.maker);
                     sentMaker = current == "Unsorted" ? "" : current;
                  }
                  lines.push(this.hsb.browser.assignLine(r,sentMaker,type,sub,cat,flags));
               }
            }
            i++;
         }
         if(lines.length == 0) { this.hsb.note("ASSIGN none"); return; }
         if(this.hsb.browser.saveAssign(lines))
         {
            this.rows = this.loadRows();
            this.saveNote = this.trN("saved",lines.length);
            if(ticked > 512) { this.hsb.note("ASSIGN 512 at a time"); }
            this.paint();
         }
         else { this.hsb.note("ASSIGN failed"); }
      }
   }
}
