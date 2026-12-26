-- Polypode Histoire: Journal — relevé des événements, stockage, synchro entre clients, export

local _, ns = ...
local P = Polypode -- dépendance obligatoire (## Dependencies: Polypode), chargée avant nous
local L = ns.L

-- JOURNAL COMMUN : chaque client note les événements de SON personnage, les envoie aux clients
-- connectés (message HIST) et garde aussi ceux qu'il reçoit ; tous les clients tiennent donc le
-- même journal. Les comptes partagent souvent un seul dossier SavedVariables (jonctions) : le
-- dernier client qui quitte écrit le fichier, d'où la synchro systématique et, à chaque client qui
-- s'annonce (HELLO/HI), le renvoi des événements de la session en cours.
--
-- Événement = texte « heure~nom-royaume~type~champ1~champ2... » (heure serveur, GetServerTime),
-- rangé par jour local dans PolypodeHistoireData.days["AAAA-MM-JJ"], trié par heure ; le texte
-- entier sert d'identifiant (doublon ignoré). Types :
--   in / out          connexion / déconnexion
--   grp  équipe~n     l'équipe s'est groupée au complet (noté par son leader)
--   lvl  niveau       niveau atteint
--   ach  id           haut fait obtenu (pas ceux déjà obtenus par le compte)
--   ilvl nouveau~ancien  niveau d'objet équipé, sans décimales, quand il dépasse le plus haut connu
--   enter nom~difficulté~genre  entrée dans un gouffre, un donjon ou un raid (genre : delve / party / raid)
--   delve nom~palier~section~durée  gouffre terminé (section : étape du scénario, pour les gouffres en
--                     plusieurs parties ; palier « 0 » dans les anciens événements = inconnu)
--   dng  nom~difficulté~durée  donjon terminé (dernier boss du Journal des donjons vaincu, hors clé M+)
--   mplus nom~niveau~àTemps(1/0)~améliorations~durée  clé mythique+ terminée
--   boss nom~difficulté~raid~durée  boss de raid vaincu
--   toy  id~nom       jouet obtenu (id d'objet)
--   mount id~nom      monture obtenue (mountID)
--   pet  id~nom       mascotte obtenue (speciesID)
--   rcp  métier~nombre~ids~noms  recettes apprises (1.17.0) : regroupées par métier pendant
--                     RECIPE_BATCH secondes ; ids (10 au plus) séparés par « , », noms (3 au plus)
--                     par « ; »
--   skl  id~palier~nom  palier de crochetage atteint (WoW Forever, 1.38.0 : tous les SKILL_STEP points)
--   renown id~niveau~faction  palier de renom atteint (faction majeure)
--   rep  id~rang~faction~niveau  rang de réputation atteint (rang = texte du jeu : « Révéré », rang
--                     d'amitié… ; niveau = numéro du rang), noté seulement en montant
--   friend nom~+/-~c/b  ami ajouté (+) ou retiré (-) : c = ami du personnage, b = ami Battle.net (BattleTag
--                     sans son numéro)
--   guild nom~+/-     guilde rejointe ou quittée
--   club nom~+/-~c/b  communauté rejointe ou quittée (c = de personnage, b = Battle.net)
--   durée : secondes depuis l'entrée, ou depuis le précédent gouffre / donjon / boss terminé dans la
--   même instance (clé M+ : temps du chrono) ; vide si inconnue (absente des anciens événements).
-- Messages : HIST:token:E:<événement> (nouvel événement), HIST:token:R:<événement> (retrait :
-- déconnexion annulée, déco-reco ou session courte : seulement de son personnage),
-- HIST:token:D:<événement> (supprimé à la main, clic droit : de n'importe quel client de l'équipe),
-- HIST:token:P:<AAAA-MM-JJ> (export : jours antérieurs retirés).

local MESSAGE_TYPE = "HIST"
local SEP = "~"
local FORMAT = 1
local LINE_OVERHEAD = 16 -- octets par événement dans le fichier en plus du texte (« "...", -- [n] »)
local DAY_OVERHEAD = 30 -- octets par jour (clé et accolades)
ns.WARN_SIZE = 2 * 1024 * 1024 -- avertissement : export conseillé
ns.ALERT_SIZE = 5 * 1024 * 1024 -- alerte (rouge)
local SESSION_RESEND_MAX = 100 -- événements de la session renvoyés à un client qui s'annonce
-- Événements retirés, gardés dans store.deleted ([événement] = "D:<heure>" suppression à la main,
-- "R:<heure>" retrait automatique) pour qu'un lecteur du fichier (site Histoire, historique cumulé)
-- les retire aussi ; oubliés au chargement après DELETED_KEEP secondes.
local DELETED_KEEP = 120 * 86400
local GROUP_MERGE_DELAY = 2 -- secondes : regroupe les GROUP_ROSTER_UPDATE rapprochés
local ILVL_DELAY = 3 -- secondes : regroupe les changements d'équipement
local SHORT_DELAY = 180 -- secondes : déco-reco ou session plus courtes ne sont pas notées
local REENTRY_DELAY = 900 -- secondes : retour dans la même instance (mort, sortie) sans nouvelle entrée
local COMPLETION_KINDS = { delve = true, dng = true, mplus = true, boss = true }
local DELVES_HEADER_WIDGET = Enum and Enum.UIWidgetVisualizationType
	and Enum.UIWidgetVisualizationType.ScenarioHeaderDelves or 29 -- en-tête de scénario d'un gouffre

local store -- = PolypodeHistoireData : { format, days = { [jour] = { événements } }, ilvl = { [clé] = n }, cutoff }
local seen = {} -- [événement] = true, index des doublons (construit au chargement)
local sessionEvents = {} -- événements du personnage joué pendant la session (renvoyés aux clients qui s'annoncent)
local size = 0 -- taille estimée du journal dans le fichier (octets)
local count = 0 -- nombre d'événements
local withdrawn = {} -- [événement] = "R" / "D", retirés pendant la session (renvoyés aux clients qui s'annoncent)
local reloading -- /reload en cours : PLAYER_LOGOUT n'est pas une déconnexion
local loginEvent, loginTime -- événement « in » de la session (nil si reconnexion rapide) et son heure
local visit -- instance en cours : { id, name, start, last, kills } (UpdateVisit) ; left / leftAt : celle qu'on vient de quitter
local left, leftAt
local delveState -- gouffre en cours : { tier, section } relevés pendant le scénario (UpdateDelveState)
local loggedOut -- déconnexion traitée par Logout / Quit (annulée par CancelLogout) : événement « out »
-- noté, "short" si la session était trop courte (connexion retirée, rien de noté), ou "skip" (idem,
-- connexion déjà supprimée à la main)

-- OUTILS ------------------------------------------------------------------------------------------

-- Champ sûr : ni séparateur, ni code de couleur, ni saut de ligne.
local function Clean(value)
	return (tostring(value == nil and "" or value):gsub("[~|\r\n]", " "))
end

local function DayOf(time)
	return date("%Y-%m-%d", time)
end
ns.DayOf = DayOf

-- Découpe un événement : heure (nombre), clé, type, puis les champs.
local function Parse(event)
	local fields = { strsplit(SEP, event) }
	return tonumber(fields[1]), fields[2], fields[3], fields
end
ns.Parse = Parse

-- CLÉ DU PERSONNAGE (1.16.1). Retail : « Prénom-Royaume » (P.GetCharKey). WoW Forever : le royaume
-- (GetRealmName, « CAMWOW EU4 Realm 7 PvE ») est celui de la couche du serveur et change d'une
-- session à l'autre ; le journal note donc « Prénom Nom » (noms uniques par région), toujours avec
-- une espace (le site Histoire le reconnaît ainsi), nom de famille d'UnitName. Repli sur
-- P.GetCharKey si le nom de famille est inconnu ou Polypode trop ancien.
function ns.CharKey()
	if P.HasSurnames and P.HasSurnames() and P.UnitNameParts then
		local name, _, surname = P.UnitNameParts("player")
		if name and surname and surname ~= "" then
			return name .. " " .. surname
		end
	end
	return P.GetCharKey()
end

-- Clé du personnage joué, nouvelle ou ancienne forme (événements notés avant la 1.16.1).
local function IsMine(key)
	return key == ns.CharKey() or key == P.GetCharKey()
end

-- Entrée du roster de Polypode d'une clé « Prénom-Royaume », ou d'une clé « Prénom Nom » (Forever,
-- cherchée par prénom et nom de famille). nil si inconnue.
function ns.RosterEntry(key)
	local roster = P.db and P.db.roster
	if not roster or not key then
		return nil
	end
	if roster[key] then
		return roster[key]
	end
	local first, surname = key:match("^(%S+) (.+)$")
	if first then
		for _, entry in pairs(roster) do
			if entry.name == first and entry.surname == surname then
				return entry
			end
		end
	end
	return nil
end

-- Identité d'un personnage pour regrouper ses événements (séances, lignes, pistes de la frise) :
-- Forever, « Prénom Nom » pour toute clé dont le roster connaît le nom de famille (anciennes clés
-- « Prénom-Royaume » de chaque couche comprises) ; sinon la clé telle quelle.
function ns.Identity(key)
	local entry = key and P.db and P.db.roster and P.db.roster[key]
	if entry and entry.name and entry.surname and entry.surname ~= "" then
		return entry.name .. " " .. entry.surname
	end
	return key
end

-- Événement reçu : accepté seulement de son personnage. Clé « Prénom Nom » (Forever, 1.16.1) :
-- comparée au nom de l'expéditeur par P.FullName ; sinon P.IsSender (clé de roster).
local function FromItsCharacter(sender, key)
	if not key then
		return false
	end
	if not key:find("-", 1, true) and key:find(" ", 1, true) and P.FullName then
		return P.FullName(sender) == P.FullName(key)
	end
	return P.IsSender and P.IsSender(sender, key) or false
end

local function Refresh()
	if ns.Refresh then
		ns.Refresh()
	end
end

-- STOCKAGE ----------------------------------------------------------------------------------------

-- Ajoute un événement à son jour (trié par heure) ; faux si doublon, mal formé, antérieur au
-- dernier export ou supprimé à la main. Retiré automatiquement (« R ») : refusé, sauf restore
-- (événement renvoyé par son personnage ou déconnexion annulée), qui efface la trace du retrait.
local function Insert(event, restore)
	if seen[event] then
		return false
	end
	local deleted = store.deleted and store.deleted[event]
	if deleted then
		if deleted:sub(1, 1) == "D" or not restore then
			return false
		end
		store.deleted[event] = nil
	end
	local time, key, kind = Parse(event)
	if not time or not key or not kind then
		return false
	end
	local day = DayOf(time)
	if store.cutoff and day < store.cutoff then
		return false
	end
	local list = store.days[day]
	if not list then
		list = {}
		store.days[day] = list
		size = size + DAY_OVERHEAD
	end
	local index = #list + 1
	while index > 1 and (tonumber((strsplit(SEP, list[index - 1]))) or 0) > time do
		index = index - 1
	end
	table.insert(list, index, event)
	seen[event] = true
	size = size + #event + LINE_OVERHEAD
	count = count + 1
	return true
end

-- Retire un événement (déconnexion annulée).
local function Remove(event)
	if not seen[event] then
		return
	end
	local list = store.days[DayOf(Parse(event))]
	for i = #(list or {}), 1, -1 do
		if list[i] == event then
			table.remove(list, i)
			break
		end
	end
	seen[event] = nil
	size = size - #event - LINE_OVERHEAD
	count = count - 1
end

-- Recalcule l'index et la taille (chargement, export).
local function Reindex()
	seen, size, count = {}, 0, 0
	for _, list in pairs(store.days) do
		size = size + DAY_OVERHEAD
		for _, event in ipairs(list) do
			seen[event] = true
			size = size + #event + LINE_OVERHEAD
			count = count + 1
		end
	end
end

function ns.GetDays()
	return store and store.days or {}
end

function ns.GetSize()
	return size, count
end

-- SYNCHRO -----------------------------------------------------------------------------------------

local function Send(kind, payload, target)
	local token = P.GetTeamToken and P.GetTeamToken()
	if not token or not P.WhisperOnline then
		return
	end
	local message = MESSAGE_TYPE .. ":" .. token .. ":" .. kind .. ":" .. payload
	if #message <= (P.MAX_MESSAGE_LENGTH or 255) then
		P.WhisperOnline(message, target)
	end
end

ns.Send = Send -- aussi pour les relevés de statistiques (Stats.lua)
ns.FromItsCharacter = FromItsCharacter

-- Note un événement du personnage joué, à l'heure donnée, et l'envoie aux clients connectés.
local function RecordAt(time, kind, ...)
	local parts = { time, ns.CharKey(), kind }
	for i = 1, select("#", ...) do
		parts[#parts + 1] = Clean((select(i, ...)))
	end
	local event = table.concat(parts, SEP)
	if Insert(event) then
		sessionEvents[#sessionEvents + 1] = event
		Send("E", event)
		Refresh()
	end
	return event
end

-- Note un événement du personnage joué, maintenant.
local function Record(kind, ...)
	return RecordAt(GetServerTime(), kind, ...)
end

-- Garde la trace d'un événement retiré (kind "D" ou "R" ; une suppression à la main l'emporte).
local function MarkDeleted(event, kind)
	local known = store.deleted[event]
	if kind == "D" or not known then
		store.deleted[event] = kind .. ":" .. GetServerTime()
	end
end

-- Retire un événement du personnage joué, ici et chez les clients connectés (renvoyé à ceux qui
-- s'annoncent ensuite).
local function Withdraw(event)
	Remove(event)
	MarkDeleted(event, "R")
	withdrawn[event] = withdrawn[event] or "R"
	Send("R", event)
	Refresh()
end

-- Supprime des événements à la main (clic droit dans la fenêtre), ici et chez les clients connectés.
function ns.Delete(list)
	for _, event in ipairs(list) do
		Remove(event)
		MarkDeleted(event, "D")
		withdrawn[event] = "D"
		Send("D", event)
	end
	Refresh()
end

-- Purge des jours antérieurs à cutoff (export, ici ou sur un autre client).
local function ApplyCutoff(cutoff)
	if not cutoff or (store.cutoff and store.cutoff >= cutoff) then
		return
	end
	store.cutoff = cutoff
	for day in pairs(store.days) do
		if day < cutoff then
			store.days[day] = nil
		end
	end
	Reindex()
	Refresh()
end

-- Message reçu (token déjà vérifié par Polypode) : « type:contenu ».
local function OnMessage(rest, sender)
	local kind, payload = strsplit(":", rest or "", 2)
	if not payload or not store then
		return
	end
	if kind == "P" then
		if payload:match("^%d%d%d%d%-%d%d%-%d%d$") then
			ApplyCutoff(payload)
		end
		return
	end
	if kind == "S" then
		-- Relevés de statistiques (Stats.lua, 1.24.0) : vérifiés là-bas.
		if ns.OnStatsMessage then
			ns.OnStatsMessage(payload, sender)
		end
		return
	end
	if kind == "D" then
		-- Suppression à la main : de n'importe quel client de l'équipe (token vérifié).
		if seen[payload] then
			Remove(payload)
			Refresh()
		end
		MarkDeleted(payload, "D")
		withdrawn[payload] = "D"
		return
	end
	-- Événement : seulement celui du personnage qui l'envoie.
	local _, key = Parse(payload)
	if not FromItsCharacter(sender, key) then
		return
	end
	if kind == "E" then
		-- Renvoyé par son personnage : un retrait automatique noté ici est annulé.
		if Insert(payload, true) then
			Refresh()
		end
	elseif kind == "R" then
		Remove(payload)
		MarkDeleted(payload, "R")
		Refresh()
	end
end

-- Un client s'annonce : il reçoit les événements de notre session (le fichier qu'il a lu au
-- lancement ne les contient pas encore).
local function OnPeer(sender)
	local first = math.max(1, #sessionEvents - SESSION_RESEND_MAX + 1)
	for i = first, #sessionEvents do
		if seen[sessionEvents[i]] then
			Send("E", sessionEvents[i], sender)
		end
	end
	for event, kind in pairs(withdrawn) do
		Send(kind, event, sender)
	end
	if ns.OnStatsPeer then
		ns.OnStatsPeer(sender)
	end
end

-- RELEVÉS -----------------------------------------------------------------------------------------

-- Niveau d'objet équipé (sans décimales) : noté quand il dépasse le plus haut connu ; la première
-- lecture d'un personnage ne sert que de référence.
local ilvlPending
local function CheckItemLevel()
	ilvlPending = nil
	if not GetAverageItemLevel then
		return
	end
	local _, equipped = GetAverageItemLevel()
	local level = equipped and math.floor(equipped)
	if not level or level <= 0 then
		return
	end
	local key = ns.CharKey()
	local previous = store.ilvl[key] or store.ilvl[P.GetCharKey()]
	if previous and level > previous then
		Record("ilvl", level, previous)
	end
	if not previous or level > previous then
		store.ilvl[key] = level
	end
end

-- Équipes dont le personnage joué est le leader et dont tous les membres sont dans le groupe ;
-- seul le passage à « au complet » est noté (état initial relevé sans rien noter).
local teamComplete = {}
local groupPending
local function CheckTeams(silent)
	groupPending = nil
	if not (P.GetTeams and P.GetTeamMembers and P.GetTeamLeader and P.FindGroupUnit) then
		return
	end
	local own = P.GetCharKey()
	for name in pairs(P.GetTeams()) do
		local complete, members = false, 0
		if P.GetTeamLeader(name) == own and IsInGroup() then
			complete = true
			for key in pairs(P.GetTeamMembers(name) or {}) do
				members = members + 1
				if key ~= own and not P.FindGroupUnit(key) then
					complete = false
				end
			end
			complete = complete and members > 1
		end
		if complete and not teamComplete[name] and not silent then
			Record("grp", name, members)
		end
		teamComplete[name] = complete
	end
end

local function Secret(value)
	return issecretvalue and issecretvalue(value)
end

-- DONJONS : FIN ------------------------------------------------------------------------------------

local IS_RETAIL = (select(4, GetBuildInfo()) or 0) >= 100000
local foreverIndex -- [numéro de combat] = { key, bosses } (Donjons.lua, construit à la première demande)

-- WoW Forever : donjon de la table Donjons.lua dont le boss fait partie, ou nil.
local function ForeverDungeon(encounterID)
	if IS_RETAIL or not ns.FOREVER_DUNGEONS then
		return nil
	end
	if not foreverIndex then
		foreverIndex = {}
		for key, bosses in pairs(ns.FOREVER_DUNGEONS) do
			for _, ids in ipairs(bosses) do
				for _, id in ipairs(ids) do
					foreverIndex[id] = { key = key, bosses = bosses }
				end
			end
		end
	end
	return foreverIndex[encounterID]
end

-- Numéro du donjon dans le Journal des donjons pour l'instance en cours, ou nil. EJ_GetInstanceForMap
-- (carte de l'interface) renvoie 0 dans les donjons de Midnight : repli sur
-- C_EncounterJournal.GetInstanceForGameMap (numéro d'instance de GetInstanceInfo).
local function JournalInstance()
	local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
	local journalID = mapID and EJ_GetInstanceForMap and EJ_GetInstanceForMap(mapID)
	if (not journalID or journalID == 0) and C_EncounterJournal and C_EncounterJournal.GetInstanceForGameMap then
		journalID = C_EncounterJournal.GetInstanceForGameMap((select(8, GetInstanceInfo())))
	end
	return journalID and journalID ~= 0 and journalID or nil
end

-- Numéros de combat des boss du Journal des donjons pour l'instance en cours, dans l'ordre du journal,
-- ou nil. Sur Midnight, EJ_GetEncounterInfoByIndex(index, donjon) ne renvoie rien : le donjon est
-- d'abord choisi par EJ_SelectInstance (pas pendant que le Journal des donjons est ouvert, pour ne pas
-- changer ce qu'il montre : appel avec le donjon en argument, comme avant).
local function JournalBosses()
	if not EJ_GetEncounterInfoByIndex then
		return nil
	end
	local ok, list = pcall(function()
		local journalID = JournalInstance()
		if not journalID then
			return nil
		end
		local journalOpen = EncounterJournal and EncounterJournal:IsShown()
		if EJ_SelectInstance and not journalOpen then
			EJ_SelectInstance(journalID)
		end
		local ids = {}
		local index = 1
		while true do
			local name, _, _, _, _, _, dungeonEncounterID
			if journalOpen or not EJ_SelectInstance then
				name, _, _, _, _, _, dungeonEncounterID = EJ_GetEncounterInfoByIndex(index, journalID)
			else
				name, _, _, _, _, _, dungeonEncounterID = EJ_GetEncounterInfoByIndex(index)
			end
			if not name or not dungeonEncounterID then
				break
			end
			ids[#ids + 1] = { dungeonEncounterID, name = name }
			index = index + 1
		end
		return ids
	end)
	return ok and list and #list > 0 and list or nil
end

-- Nombre de boss (chacun = liste de ses numéros de combat) tués.
local function KilledCount(bosses, kills)
	local killed = 0
	for _, ids in ipairs(bosses) do
		for _, id in ipairs(ids) do
			if kills[id] then
				killed = killed + 1
				break
			end
		end
	end
	return killed
end

-- Avancée du donjon après la mort de ce boss : clé si le donjon est terminé (une fin par clé et par
-- visite) ou nil, boss tués, nombre de boss (nil si inconnu). record = visit.kills.
-- WoW Forever (Donjons.lua) : tous les boss obligatoires tués pendant la visite, dans n'importe quel
-- ordre ; le donjon reconnu reste celui de la visite (record.dungeon), même pour un boss rare hors
-- table. Sinon, Journal des donjons : dernier boss du journal (arrivée en cours de donjon) ou tous
-- ses boss tués.
local function DungeonProgress(encounterID, record)
	local forever = ForeverDungeon(encounterID)
	local key = forever and forever.key or record.dungeon
	if key and ns.FOREVER_DUNGEONS[key] then
		record.dungeon = key
		local bosses = ns.FOREVER_DUNGEONS[key]
		local killed = KilledCount(bosses, record.kills)
		local final = ns.FOREVER_FINAL and ns.FOREVER_FINAL[key]
		local finalKilled = final and KilledCount({ final }, record.kills) == 1
		return (killed == #bosses or finalKilled) and key or nil, killed, #bosses
	end
	local bosses = JournalBosses()
	if not bosses then
		return nil
	end
	local killed = KilledCount(bosses, record.kills)
	local done = (bosses[#bosses][1] == encounterID or killed == #bosses) and "journal" or nil
	return done, killed, #bosses
end

-- Vérification du donjon (1.28.0) : à l'entrée et par /poly donjon, dit si l'addon saura noter la
-- fin du donjon en cours, et sur quel boss. Message dans la fenêtre de discussion (lu avant le premier
-- combat) ; donjon inconnu : aussi au centre de l'écran à l'entrée. detail : numéros d'instance, de
-- journal et de combat de chaque boss, à donner pour compléter Donjons.lua (README, « Donjon inconnu »).
local function Say(text, r, g, b)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Polypode Histoire|r : " .. text, r or 1, g or 1, b or 1)
	end
end

-- WoW Forever : donjon de Donjons.lua pour ce numéro d'instance (table FOREVER_INSTANCES, ou instance
-- notée en jeu à la mort d'un boss de la table) : clé, nom du boss final ; ou nil.
local function ForeverInstance(instanceID)
	if IS_RETAIL or not instanceID or Secret(instanceID) then
		return nil
	end
	local known = ns.FOREVER_INSTANCES and ns.FOREVER_INSTANCES[instanceID]
	if known and ns.FOREVER_DUNGEONS[known.key] then
		return known.key, known.final
	end
	local learned = PolypodeHistoireDB and PolypodeHistoireDB.foreverInstances
	local key = learned and learned[instanceID]
	if key and ns.FOREVER_DUNGEONS[key] then
		return key
	end
	return nil
end

-- Note l'instance du donjon de Donjons.lua dont un boss vient d'être tué (ForeverInstance).
local function LearnForeverInstance(encounterID, encounterName)
	local forever = ForeverDungeon(encounterID)
	local instanceID = select(8, GetInstanceInfo())
	if not forever or not instanceID or Secret(instanceID) then
		return
	end
	PolypodeHistoireDB = PolypodeHistoireDB or {}
	PolypodeHistoireDB.foreverInstances = PolypodeHistoireDB.foreverInstances or {}
	PolypodeHistoireDB.foreverInstances[instanceID] = forever.key
	if encounterName and encounterName ~= "?" then
		PolypodeHistoireDB.foreverBosses = PolypodeHistoireDB.foreverBosses or {}
		PolypodeHistoireDB.foreverBosses[encounterID] = encounterName
	end
end

function ns.CheckDungeon(detail, atEntry)
	local name, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	if instanceType ~= "party" or Secret(name) then
		if not atEntry then
			Say(L["pas dans un donjon."])
		end
		return
	end
	local bosses = JournalBosses()
	local key, finalName
	for _, boss in ipairs(bosses or {}) do
		local forever = ForeverDungeon(boss[1])
		if forever then
			key = forever.key
			break
		end
	end
	-- Journal des donjons muet (Mortemines sur Forever) : donjon retrouvé par son numéro d'instance.
	if not key then
		key, finalName = ForeverInstance(instanceID)
	end
	local function BossName(ids)
		for _, boss in ipairs(bosses or {}) do
			for _, id in ipairs(ids) do
				if boss[1] == id then
					return boss.name
				end
			end
		end
		local learned = PolypodeHistoireDB and PolypodeHistoireDB.foreverBosses
		for _, id in ipairs(ids) do
			if learned and learned[id] then
				return learned[id]
			end
		end
		return finalName or "?"
	end
	if key then
		local final = ns.FOREVER_FINAL and ns.FOREVER_FINAL[key]
		if final then
			Say(L["%s reconnu (%d boss) : fin notée à la mort de %s."]:format(name, #ns.FOREVER_DUNGEONS[key],
				BossName(final)), 0.4, 1, 0.4)
		else
			Say(L["%s reconnu (%d boss) : fin notée quand tous les boss sont tués."]:format(name,
				#ns.FOREVER_DUNGEONS[key]), 0.4, 1, 0.4)
		end
	elseif bosses then
		Say(L["%s reconnu (%d boss) : fin notée à la mort de %s."]:format(name, #bosses, bosses[#bosses].name),
			0.4, 1, 0.4)
	else
		local text = L["%s inconnu : la fin du donjon ne sera pas notée. Tapez /poly donjon et donnez le résultat."]
			:format(name)
		Say(text, 1, 0.5, 0)
		if atEntry and UIErrorsFrame then
			UIErrorsFrame:AddMessage("Polypode Histoire : " .. text, 1, 0.5, 0)
		end
	end
	if detail then
		Say(L["instance %s, journal %s, jeu %s"]:format(tostring(instanceID), tostring(JournalInstance()),
			IS_RETAIL and "Retail" or "Forever"))
		for i, boss in ipairs(bosses or {}) do
			Say(string.format("%d. %s (%s)", i, boss.name or "?", tostring(boss[1])))
		end
	end
end

if P.RegisterSlashCommand then
	ns.OnLanguageApplied(function()
		P.RegisterSlashCommand("donjon", function() ns.CheckDungeon(true) end,
			L["vérifie que Polypode Histoire saura noter la fin du donjon en cours"])
		P.RegisterSlashCommand("dungeon", function() ns.CheckDungeon(true) end) -- alias anglais, sans aide
	end)
end

-- INSTANCES : ENTRÉE ET DURÉE -------------------------------------------------------------------

-- Instance où se trouve le personnage : identifiant « instanceID-difficulté », nom, difficulté et
-- genre (delve / party / raid), ou nil hors gouffre, donjon et raid.
local function CurrentInstance()
	local name, instanceType, difficultyID, _, _, _, _, instanceID = GetInstanceInfo()
	local kind
	if difficultyID == 208 or (C_DelvesUI and C_DelvesUI.HasActiveDelve and C_DelvesUI.HasActiveDelve()) then
		kind = "delve"
	elseif instanceType == "party" or instanceType == "raid" then
		kind = instanceType
	end
	if kind and name and not Secret(name) then
		return { id = tostring(instanceID) .. "-" .. tostring(difficultyID), name = name, difficulty = difficultyID,
			kind = kind }
	end
end

-- Même instance : même numéro, même difficulté, ou difficulté 0 d'un côté (pas encore connue à
-- l'entrée : vu sur WoW Forever et Retail, « 43-0 » puis « 43-1 »).
local function SameInstance(a, b)
	if not a or not b then
		return false
	end
	local ia, da = a:match("^(.-)%-(%d+)$")
	local ib, db = b:match("^(.-)%-(%d+)$")
	if not ia or not ib then
		return a == b
	end
	return ia == ib and (da == db or da == "0" or db == "0")
end

-- Entrée notée à l'heure donnée ; difficulté encore à 0 : relue 3 s plus tard, si on est toujours dans
-- l'instance.
local function RecordEnter(current, time)
	local function write()
		local _, _, difficultyID, _, _, _, _, instanceID = GetInstanceInfo()
		if current.difficulty == 0 and difficultyID and not Secret(difficultyID) and difficultyID ~= 0
			and current.id:match("^(.-)%-") == tostring(instanceID) then
			current.difficulty = difficultyID
		end
		RecordAt(time, "enter", current.name, current.difficulty, current.kind)
	end
	if current.difficulty == 0 then
		C_Timer.After(3, write)
	else
		write()
	end
end

-- Après un /reload dans l'instance : début et dernière fin retrouvés dans le journal (dernière
-- entrée du personnage dans cette instance, aujourd'hui ou la veille).
local function RestoreVisit(current)
	local now = GetServerTime()
	local start, last
	for _, day in ipairs({ DayOf(now - 86400), DayOf(now) }) do
		for _, event in ipairs(store.days[day] or {}) do
			local time, eventKey, kind, fields = Parse(event)
			if IsMine(eventKey) and kind == "enter" and fields[4] == current.name then
				start, last = time, nil
			elseif IsMine(eventKey) and start and COMPLETION_KINDS[kind] then
				last = time
			end
		end
	end
	current.start, current.last = start, last
	return current
end

-- Donjon fait en partie : visite d'un donjon quittée (à l'heure donnée) avec au moins un boss tué et
-- sans fin notée → événement « dngp » nom~difficulté~boss tués~nombre de boss~durée, une fois par
-- visite (done.partial). Renvoie l'événement noté ou nil.
local function NotePartial(v, time)
	local record = v and v.kind == "party" and v.kills
	if not record or (record.killed or 0) == 0 or next(record.done) then
		return nil
	end
	record.done.partial = true
	return RecordAt(time, "dngp", v.name, v.difficulty, record.killed, record.total or "",
		v.start and (time - (v.last or v.start)) or "")
end

-- Instance quittée et pas reprise : donjon fait en partie noté à l'heure de la sortie.
local function FlushLeft()
	if left then
		NotePartial(left, leftAt)
	end
	left = nil
end

-- À chaque PLAYER_ENTERING_WORLD : entrée notée en arrivant dans une nouvelle instance (pas au
-- /reload, pas en y revenant moins de REENTRY_DELAY après l'avoir quittée). Instance quittée :
-- gardée dans left, puis donjon fait en partie noté si on n'y est pas revenu après REENTRY_DELAY
-- (ou dès l'entrée dans une autre instance, la déconnexion, la réinitialisation du donjon).
local function UpdateVisit(isReload)
	local current = CurrentInstance()
	if not current then
		if visit then
			local gone = visit
			left, leftAt = gone, GetServerTime()
			C_Timer.After(REENTRY_DELAY + 1, function()
				if left == gone then
					FlushLeft()
				end
			end)
		end
		visit = nil
		return
	end
	if visit and SameInstance(visit.id, current.id) then
		if visit.difficulty == 0 then
			visit.difficulty = current.difficulty
		end
		return
	end
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	local saved = PolypodeHistoireChar.dungeonKills
	if isReload then
		visit = RestoreVisit(current)
		-- boss tués avant le /reload, gardés dans le fichier du personnage
		if saved and SameInstance(saved.id, current.id) then
			visit.kills = saved
		end
	elseif left and SameInstance(left.id, current.id) and GetServerTime() - leftAt < REENTRY_DELAY then
		visit = left
		if visit.difficulty == 0 then
			visit.difficulty = current.difficulty
		end
	elseif saved and SameInstance(saved.id, current.id) and saved.at and GetServerTime() - saved.at < REENTRY_DELAY then
		-- reconnexion (déconnexion voulue ou non) dans le même donjon : la visite continue, la partie
		-- notée à la déconnexion est retirée
		if saved.partialEvent then
			Withdraw(saved.partialEvent)
			saved.done.partial = nil
		end
		current.start, current.last = saved.start, saved.last
		saved.at, saved.partialEvent = nil, nil
		visit = current
		visit.kills = saved
	else
		if visit then
			-- passage direct d'une instance à une autre
			left, leftAt = visit, GetServerTime()
		end
		FlushLeft()
		current.start = GetServerTime()
		RecordEnter(current, current.start)
		if current.kind == "party" then
			C_Timer.After(4, function()
				if visit == current then
					ns.CheckDungeon(false, true)
				end
			end)
		end
		visit = current
	end
	if not visit.kills then
		visit.kills = { id = current.id, kills = {}, done = {} }
	end
	PolypodeHistoireChar.dungeonKills = visit.kills
	left = nil
end

-- Durée depuis l'entrée ou la précédente fin dans l'instance (secondes, "" si inconnue) ; la fin
-- notée devient le départ de la suivante.
local function Elapsed()
	if not visit then
		return ""
	end
	local now, from = GetServerTime(), visit.last or visit.start
	visit.last = now
	return from and (now - from) or ""
end

-- SORTIES DE GUILDE (1.34.0, Guilde.lua) : membres de la guilde présents pendant la visite, réunis
-- dans visit.kills.guild (gardé au /reload et à la reconnexion avec les boss tués) ; ligne de la
-- sortie réécrite à chaque boss tué et à la fin (fin = donjon terminé, clé M+, ou tous les boss
-- du raid connus du Journal des donjons).
local function CollectGuildRun()
	local record = visit and visit.kind ~= "delve" and visit.kills
	if record and ns.GuildRunCollect then
		record.guild = record.guild or {}
		pcall(ns.GuildRunCollect, record.guild)
	end
end

local function NoteGuildRun(mplus)
	local v = visit
	local record = v and v.kind ~= "delve" and v.kills
	if not (record and ns.NoteGuildRun) then
		return
	end
	record.guild = record.guild or {}
	record.guildStart = record.guildStart or v.start or GetServerTime()
	if mplus then
		record.mplus = true
	end
	local done = record.mplus or false
	for key in pairs(record.done or {}) do
		if key ~= "partial" then
			done = true
		end
	end
	local killed, total = record.killed, record.total
	if v.kind == "raid" then
		killed = 0
		for _ in pairs(record.kills) do
			killed = killed + 1
		end
		if not record.total then
			local bosses = JournalBosses()
			record.total = bosses and #bosses or nil
		end
		total = record.total
		done = total and killed >= total or false
	elseif mplus and (killed or 0) == 0 then
		killed = 1 -- clé terminée : les boss n'y sont pas comptés (OnEncounterEnd hors clé seulement)
	end
	local ok, err = pcall(ns.NoteGuildRun, {
		key = record.guildStart .. "~" .. (v.id:match("^(.-)%-") or v.id),
		start = record.guildStart, last = GetServerTime(), name = v.name, difficulty = v.difficulty, kind = v.kind,
		done = done, killed = killed, total = total, members = record.guild,
	})
	if not ok then
		P.Debug("Histoire sortie de guilde : " .. tostring(err))
	end
end

local function OnEncounterEnd(encounterID, encounterName, difficultyID, _, success)
	if Secret(success) or success ~= 1 or Secret(encounterID) then
		return
	end
	local instanceName, instanceType = GetInstanceInfo()
	if Secret(encounterName) then
		encounterName = "?"
	end
	if instanceType == "raid" then
		Record("boss", encounterName, difficultyID, instanceName, Elapsed())
		if visit and visit.kills then
			if visit.difficulty == 0 and not Secret(difficultyID) then
				visit.difficulty = difficultyID
			end
			visit.kills.kills[encounterID] = true
			NoteGuildRun()
		end
	elseif instanceType == "party" then
		local isChallenge = C_ChallengeMode and C_ChallengeMode.IsChallengeModeActive
			and C_ChallengeMode.IsChallengeModeActive()
		if isChallenge then
			return
		end
		if visit and visit.difficulty == 0 and not Secret(difficultyID) then
			visit.difficulty = difficultyID
		end
		-- boss tués pendant la visite (sans visite connue : ce seul boss)
		LearnForeverInstance(encounterID, encounterName)
		local record = visit and visit.kills or { kills = {}, done = {} }
		local new = not record.kills[encounterID]
		record.kills[encounterID] = true
		local key, killed, total = DungeonProgress(encounterID, record)
		if killed then
			record.killed, record.total = killed, total
		elseif new then
			record.killed, record.total = (record.killed or 0) + 1, nil -- donjon inconnu : boss distincts
		end
		if key and not record.done[key] then
			record.done[key] = true
			Record("dng", instanceName, difficultyID, Elapsed())
		end
		if visit and visit.kills == record then
			NoteGuildRun()
		end
	end
end

local function InDelve()
	local _, _, difficultyID = GetInstanceInfo()
	return (C_DelvesUI and C_DelvesUI.HasActiveDelve and C_DelvesUI.HasActiveDelve()) or difficultyID == 208
end

-- Texte sûr (ni secret, ni vide), sinon nil.
local function SafeText(value)
	if value == nil or Secret(value) then
		return nil
	end
	value = tostring(value)
	return value ~= "" and value or nil
end

-- Palier et section du gouffre en cours. Palier : texte de l'en-tête du scénario (widget
-- ScenarioHeaderDelves de l'étape, comme Blizzard_UIWidgetTemplateScenarioHeaderDelves), sinon
-- C_DelvesUI.GetActiveDelveTier (données du groupe à l'entrée : 0 en solo). Section : titre de
-- l'étape du scénario.
local function ReadDelveState()
	local state = {}
	if C_ScenarioInfo and C_ScenarioInfo.GetScenarioStepInfo then
		local ok, step = pcall(C_ScenarioInfo.GetScenarioStepInfo)
		if ok and step then
			state.section = SafeText(step.title)
			local setID = step.widgetSetID
			if setID and not Secret(setID) and C_UIWidgetManager and C_UIWidgetManager.GetAllWidgetsBySetID
				and C_UIWidgetManager.GetScenarioHeaderDelvesWidgetVisualizationInfo then
				local okWidgets, widgets = pcall(C_UIWidgetManager.GetAllWidgetsBySetID, setID)
				for _, widget in ipairs(okWidgets and widgets or {}) do
					if widget.widgetType == DELVES_HEADER_WIDGET then
						local okInfo, info = pcall(C_UIWidgetManager.GetScenarioHeaderDelvesWidgetVisualizationInfo,
							widget.widgetID)
						local tier = okInfo and info and SafeText(info.tierText)
						state.tier = tier and tier:match("%d+") or state.tier
					end
				end
			end
		end
	end
	if not state.tier and C_DelvesUI and C_DelvesUI.GetActiveDelveTier then
		local ok, info = pcall(C_DelvesUI.GetActiveDelveTier)
		local tier = ok and info and info.tier
		if tier and not Secret(tier) and tier > 0 then
			state.tier = tostring(tier)
		end
	end
	return state
end

-- Relevé gardé pendant le gouffre : à SCENARIO_COMPLETED, l'étape peut déjà être passée.
local function UpdateDelveState()
	if InDelve() then
		local state = ReadDelveState()
		delveState = { tier = state.tier or (delveState and delveState.tier), section = state.section
			or (delveState and delveState.section) }
	else
		delveState = nil
	end
end

local function OnScenarioCompleted()
	if not InDelve() then
		return
	end
	local name = GetInstanceInfo()
	local state = ReadDelveState()
	local tier = state.tier or (delveState and delveState.tier) or ""
	local section = (delveState and delveState.section) or state.section or ""
	if section == name then
		section = ""
	end
	Record("delve", name, tier, section, Elapsed())
end

local function OnChallengeCompleted()
	if not (C_ChallengeMode and C_ChallengeMode.GetChallengeCompletionInfo) then
		return
	end
	local ok, info = pcall(C_ChallengeMode.GetChallengeCompletionInfo)
	if not ok or not info or not info.mapChallengeModeID or info.mapChallengeModeID == 0 or info.practiceRun then
		return
	end
	local name = C_ChallengeMode.GetMapUIInfo and C_ChallengeMode.GetMapUIInfo(info.mapChallengeModeID)
	local elapsed = Elapsed()
	local timer = info.time and not Secret(info.time) and info.time > 0 and math.floor(info.time / 1000 + 0.5)
	Record("mplus", name or info.mapChallengeModeID, info.level, info.onTime and 1 or 0,
		info.keystoneUpgradeLevels or 0, timer or elapsed)
	NoteGuildRun(true)
end

-- Connexion : pas notée si le personnage s'est déconnecté il y a moins de SHORT_DELAY (sa
-- déconnexion est alors retirée : le journal le montre connecté sans interruption).
local function OnLogin()
	local now = GetServerTime()
	local last
	for _, day in ipairs({ DayOf(now), DayOf(now - SHORT_DELAY) }) do
		local list = store.days[day] or {}
		for i = #list, 1, -1 do
			local time, eventKey = Parse(list[i])
			if IsMine(eventKey) and (not last or time > last.time) then
				last = { time = time, event = list[i] }
				break
			end
		end
	end
	if last and select(3, Parse(last.event)) == "out" and now - last.time < SHORT_DELAY then
		Withdraw(last.event)
		loginEvent = nil
	else
		loginEvent, loginTime = Record("in"), now
	end
end

-- Déconnexion : rien de noté si la connexion date de moins de SHORT_DELAY (elle est retirée) ;
-- renvoie l'événement « out » noté, "short" ou "skip".
local logoutPartial -- { event, record } : donjon fait en partie noté à la déconnexion (retiré si elle est annulée)
local function OnLogout()
	-- donjon en cours ou quitté depuis peu : fait en partie (le suivi s'arrête avec la session)
	local v, time = visit, GetServerTime()
	if not v then
		v, time = left, leftAt
	end
	local partial = NotePartial(v, time)
	logoutPartial = partial and { event = partial, record = v.kills } or nil
	if v and v.kills then
		-- gardé dans le fichier du personnage : visite reprise à la reconnexion (UpdateVisit)
		local record = v.kills
		record.at, record.start, record.last = time, v.start, v.last
		record.partialEvent = partial or record.partialEvent
	end
	if loginEvent and GetServerTime() - loginTime < SHORT_DELAY then
		if not seen[loginEvent] then
			return "skip"
		end
		Withdraw(loginEvent)
		return "short"
	end
	return Record("out")
end

-- Déconnexion : notée et envoyée dès la demande (Logout / Quit, avant que le client se ferme),
-- retirée si elle est annulée (CancelLogout) ; sinon notée à PLAYER_LOGOUT (fermeture de la
-- fenêtre), sans envoi possible. /reload n'est pas une déconnexion.
local function OnLogoutRequested()
	if not loggedOut and store then
		loggedOut = OnLogout()
	end
end

local function OnLogoutCancelled()
	if logoutPartial then
		Withdraw(logoutPartial.event)
		logoutPartial.record.done.partial = nil
		logoutPartial.record.partialEvent = nil
		logoutPartial = nil
	end
	if loggedOut == "short" then
		-- Session courte : la connexion retirée est remise.
		withdrawn[loginEvent] = nil
		if Insert(loginEvent, true) then
			Send("E", loginEvent)
			Refresh()
		end
	elseif loggedOut and loggedOut ~= "skip" then
		Withdraw(loggedOut)
	end
	loggedOut = nil
end

-- EXPORT ------------------------------------------------------------------------------------------

-- Premier jour gardé après un export : le 1er du mois précédent.
local function KeepFrom()
	local now = date("*t")
	local year, month = now.year, now.month - 1
	if month == 0 then
		year, month = year - 1, 12
	end
	return string.format("%04d-%02d-01", year, month)
end
ns.KeepFrom = KeepFrom

-- Jours exportables (antérieurs à KeepFrom) et leur nombre d'événements.
function ns.ExportableDays()
	local cutoff, days, events = KeepFrom(), 0, 0
	for day, list in pairs(store and store.days or {}) do
		if day < cutoff then
			days = days + 1
			events = events + #list
		end
	end
	return days, events, cutoff
end

-- Ajoute les jours antérieurs à KeepFrom à l'archive (addon chargé à la demande
-- Polypode_Histoire_Archive, fichier gardé et complété), puis les retire du journal ici et chez
-- les clients connectés. Renvoie true, ou false et la raison.
function ns.Export()
	local days, events, cutoff = ns.ExportableDays()
	if days == 0 then
		return false, L["rien à exporter (seuls le mois en cours et le précédent sont dans le journal)"]
	end
	local load = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
	local ok, loaded = pcall(load, "Polypode_Histoire_Archive")
	if not ok or not loaded then
		return false, L["activez « Polypode Histoire Archive » dans la liste des AddOns, puis recommencez"]
	end
	PolypodeHistoireArchive = PolypodeHistoireArchive or {}
	local archive = PolypodeHistoireArchive
	archive.format = FORMAT
	archive.days = archive.days or {}
	for day, list in pairs(store.days) do
		if day < cutoff then
			local target = archive.days[day] or {}
			local known = {}
			for _, event in ipairs(target) do
				known[event] = true
			end
			for _, event in ipairs(list) do
				if not known[event] then
					target[#target + 1] = event
				end
			end
			table.sort(target, function(a, b)
				return (tonumber((strsplit(SEP, a))) or 0) < (tonumber((strsplit(SEP, b))) or 0)
			end)
			archive.days[day] = target
		end
	end
	archive.updated = GetServerTime()
	ApplyCutoff(cutoff)
	Send("P", cutoff)
	return true, events
end

-- ÉVÉNEMENTS ----------------------------------------------------------------------------------------

if P.RegisterMessageHandler then
	P.RegisterMessageHandler(MESSAGE_TYPE, OnMessage)
	P.RegisterPeerCallback(OnPeer)
end

for _, name in ipairs({ "Logout", "Quit", "ForceQuit" }) do
	if type(_G[name]) == "function" then
		hooksecurefunc(name, OnLogoutRequested)
	end
end
if type(CancelLogout) == "function" then
	hooksecurefunc("CancelLogout", OnLogoutCancelled)
end
if type(ReloadUI) == "function" then
	hooksecurefunc("ReloadUI", function()
		reloading = true
	end)
end
if C_UI and type(C_UI.Reload) == "function" then
	hooksecurefunc(C_UI, "Reload", function()
		reloading = true
	end)
end

-- COLLECTIONS ET RÉPUTATIONS --------------------------------------------------------------------

-- Collections (jouets, montures, mascottes) : un nom lu au moment du relevé, gardé dans l'événement.
local function OnToyAdded(itemID)
	local name
	if C_ToyBox and C_ToyBox.GetToyInfo then
		name = select(2, C_ToyBox.GetToyInfo(itemID))
	end
	name = name or (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID))
	Record("toy", itemID, name or "")
end

-- Recettes apprises (NEW_RECIPE_LEARNED, 1.17.0) : regroupées par métier, notées RECIPE_BATCH s
-- après la dernière (un maître de métier en apprend souvent plusieurs d'un coup). Rang supérieur
-- d'une recette déjà connue (recipeLevel > 1) et premières secondes après la connexion ignorés.
local RECIPE_BATCH = 3
local RECIPE_LOGIN_QUIET = 10
local RECIPE_MAX_IDS, RECIPE_MAX_NAMES = 10, 3
local pendingRecipes = {} -- [métier] = { ids = {}, names = {} }
local recipeTimer
local recipeReadyAt -- heure serveur à partir de laquelle les recettes sont notées (entrée dans le monde + RECIPE_LOGIN_QUIET)

local function RecipeProfession(recipeID)
	local ui = C_TradeSkillUI
	if ui and ui.GetProfessionInfoByRecipeID then
		local ok, info = pcall(ui.GetProfessionInfoByRecipeID, recipeID)
		if ok and info then
			local name = info.parentProfessionName ~= "" and info.parentProfessionName or info.professionName
			if name and name ~= "" and not Secret(name) then
				return name
			end
		end
	end
	if ui and ui.GetTradeSkillLineForRecipe then
		local ok, _, name = pcall(ui.GetTradeSkillLineForRecipe, recipeID)
		if ok and name and name ~= "" and not Secret(name) then
			return name
		end
	end
	return ""
end

local function RecipeName(recipeID)
	local ui = C_TradeSkillUI
	if ui and ui.GetRecipeInfo then
		local ok, info = pcall(ui.GetRecipeInfo, recipeID)
		if ok and info and info.name and not Secret(info.name) then
			return info.name
		end
	end
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(recipeID)
	return (name and not Secret(name)) and name or nil
end

local function FlushRecipes()
	recipeTimer = nil
	for profession, batch in pairs(pendingRecipes) do
		local ids, names = {}, {}
		for i = 1, math.min(#batch.ids, RECIPE_MAX_IDS) do
			ids[#ids + 1] = batch.ids[i]
		end
		for i = 1, math.min(#batch.names, RECIPE_MAX_NAMES) do
			names[#names + 1] = (batch.names[i]:gsub(";", ","))
		end
		Record("rcp", profession, #batch.ids, table.concat(ids, ","), table.concat(names, ";"))
	end
	wipe(pendingRecipes)
end

local function OnRecipeLearned(recipeID, recipeLevel)
	if Secret(recipeID) or not recipeID or (recipeLevel and not Secret(recipeLevel) and recipeLevel > 1) then
		return
	end
	if not recipeReadyAt or GetServerTime() < recipeReadyAt then
		return
	end
	local profession = RecipeProfession(recipeID)
	local batch = pendingRecipes[profession] or { ids = {}, names = {} }
	pendingRecipes[profession] = batch
	for _, known in ipairs(batch.ids) do
		if known == recipeID then
			return
		end
	end
	batch.ids[#batch.ids + 1] = recipeID
	batch.names[#batch.names + 1] = RecipeName(recipeID) or tostring(recipeID)
	if recipeTimer then
		recipeTimer:Cancel()
	end
	recipeTimer = C_Timer.NewTimer(RECIPE_BATCH, FlushRecipes)
end

local function OnMountAdded(mountID)
	local name = C_MountJournal and C_MountJournal.GetMountInfoByID and C_MountJournal.GetMountInfoByID(mountID)
	Record("mount", mountID, name or "")
end

local function OnPetAdded(petGUID)
	if not (C_PetJournal and C_PetJournal.GetPetInfoByPetID) then
		return
	end
	local ok, speciesID, _, _, _, _, _, _, name = pcall(C_PetJournal.GetPetInfoByPetID, petGUID)
	if ok and speciesID then
		Record("pet", speciesID, name or "")
	end
end

local function OnRenownChanged(factionID, newLevel, oldLevel)
	if Secret(newLevel) or not newLevel or (oldLevel and newLevel <= oldLevel) then
		return
	end
	local data = C_MajorFactions and C_MajorFactions.GetMajorFactionData and C_MajorFactions.GetMajorFactionData(factionID)
	-- Renom sans nom : compteur technique caché (ex. 2739 « Gouffres : conversion de fragments de clé
	-- de coffre ») : pas noté.
	if not data or not data.name or Secret(data.name) or data.name == "" then
		return
	end
	Record("renown", factionID, newLevel, data.name)
end

-- Rang d'une réputation (hors factions majeures, suivies par leur renom) : numéro et texte, ou nil.
-- Amitié : rang de C_GossipInfo ; sinon reaction 1..8 (FACTION_STANDING_LABEL<n>).
local function ReputationRank(factionID)
	if C_Reputation and C_Reputation.IsMajorFaction and C_Reputation.IsMajorFaction(factionID) then
		return nil
	end
	local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(factionID)
	if not data or data.isHeader and not data.isHeaderWithRep then
		return nil
	end
	if C_GossipInfo and C_GossipInfo.GetFriendshipReputation then
		local friendship = C_GossipInfo.GetFriendshipReputation(factionID)
		if friendship and friendship.friendshipFactionID and friendship.friendshipFactionID > 0 then
			local ranks = C_GossipInfo.GetFriendshipReputationRanks and C_GossipInfo.GetFriendshipReputationRanks(factionID)
			return ranks and ranks.currentLevel, friendship.reaction, data.name
		end
	end
	return data.reaction, data.reaction and _G["FACTION_STANDING_LABEL" .. data.reaction], data.name
end

-- Rangs connus du personnage joué : PolypodeHistoireChar.rep[factionID] (fichier propre au
-- personnage, écrit par son seul client). Première lecture d'une faction = référence, rien de noté.
local function OnFactionStandingChanged(factionID)
	if not factionID or Secret(factionID) then
		return
	end
	local ok, level, rank, name = pcall(ReputationRank, factionID)
	if not ok or not level or Secret(level) then
		return
	end
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	PolypodeHistoireChar.rep = PolypodeHistoireChar.rep or {}
	local known = PolypodeHistoireChar.rep[factionID]
	PolypodeHistoireChar.rep[factionID] = math.max(known or 0, level)
	if known and level > known then
		Record("rep", factionID, rank or level, name or "", level)
	end
end

-- À la connexion : rangs de référence des factions visibles dans le panneau Réputation (celles
-- des en-têtes repliés le seront à leur premier changement).
local function SeedReputations()
	if not (C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex) then
		return
	end
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	PolypodeHistoireChar.rep = PolypodeHistoireChar.rep or {}
	for i = 1, C_Reputation.GetNumFactions() do
		local data = C_Reputation.GetFactionDataByIndex(i)
		local factionID = data and data.factionID
		if factionID and not Secret(factionID) and not PolypodeHistoireChar.rep[factionID] then
			local ok, level = pcall(ReputationRank, factionID)
			if ok and level and not Secret(level) then
				PolypodeHistoireChar.rep[factionID] = level
			end
		end
	end
end

-- SOCIAL ------------------------------------------------------------------------------------------

-- Amis, guilde et communautés du personnage joué, comparés à ceux gardés dans PolypodeHistoireChar
-- (friends, bnet, guild, clubs) : chaque écart est noté. Rien n'est comparé avant SOCIAL_DELAY
-- après la connexion (listes encore incomplètes) ; un premier relevé sans référence n'en sert que.
local SOCIAL_DELAY = 10
local socialReady, socialPending

local function CharStore()
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	return PolypodeHistoireChar
end

-- Ensembles { [nom] = true } (nil si la liste n'est pas lisible) ; clubs : { [id] = { name, b } }.
local function ReadFriends()
	if not (C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex) then
		return nil
	end
	local set = {}
	for i = 1, C_FriendList.GetNumFriends() or 0 do
		local info = C_FriendList.GetFriendInfoByIndex(i)
		local name = info and info.name
		if name and not Secret(name) and name ~= "" then
			set[name] = true
		end
	end
	return set
end

local function ReadBNetFriends()
	if not (BNGetNumFriends and C_BattleNet and C_BattleNet.GetFriendAccountInfo) then
		return nil
	end
	local set = {}
	for i = 1, (BNGetNumFriends()) or 0 do
		local info = C_BattleNet.GetFriendAccountInfo(i)
		local tag = info and info.battleTag
		if tag and not Secret(tag) and tag ~= "" then
			set[(tag:gsub("#%d+$", ""))] = true
		end
	end
	return set
end

local function ReadGuild()
	if not IsInGuild then
		return nil
	end
	if not IsInGuild() then
		return ""
	end
	-- 4e retour : royaume de la guilde, nil quand c'est celui du personnage.
	local name, _, _, realm = GetGuildInfo("player")
	if name and not Secret(name) then
		if not realm or Secret(realm) or realm == "" then
			realm = GetRealmName()
		end
		return name, realm
	end
	return nil -- dans une guilde dont le nom n'est pas encore connu
end

local function ReadClubs()
	if not (C_Club and C_Club.GetSubscribedClubs) then
		return nil
	end
	local guildType = Enum and Enum.ClubType and Enum.ClubType.Guild or 2
	local bnetType = Enum and Enum.ClubType and Enum.ClubType.BattleNet or 0
	local clubs = {}
	for _, info in ipairs(C_Club.GetSubscribedClubs() or {}) do
		if info.clubId and info.clubType ~= guildType and info.name and not Secret(info.name) then
			clubs[tostring(info.clubId)] = { name = info.name, b = info.clubType == bnetType }
		end
	end
	return clubs
end

-- Écarts entre deux ensembles : ajoutés (+) puis retirés (-).
local function DiffSets(old, new, record)
	for name in pairs(new) do
		if not old[name] then
			record(name, "+")
		end
	end
	for name in pairs(old) do
		if not new[name] then
			record(name, "-")
		end
	end
end

-- Liste vide alors que la référence ne l'était pas : sans doute pas encore chargée, on attend
-- (retirer d'un coup tous ses amis ou toutes ses communautés n'est donc pas noté).
local function Usable(new, old)
	return new and not (next(new) == nil and old and next(old) ~= nil)
end

-- Ami ou communauté Battle.net (1.32.0) : propre au compte Battle.net, pas au personnage ; chaque
-- personnage le voit à sa connexion. Un seul événement : pas noté s'il l'est déjà (même genre, même
-- nom, même sens, Battle.net) depuis moins de ACCOUNT_EVENT_WINDOW (30 jours, 1.32.1 : un autre
-- personnage peut ne le voir que des jours plus tard), par n'importe quel personnage.
local ACCOUNT_EVENT_WINDOW = 30 * 86400
local function AlreadyNoted(kind, name, sign)
	local now = GetServerTime()
	local suffix = ("~" .. kind .. "~" .. Clean(name) .. "~" .. sign .. "~b"):lower()
	for back = 0, ACCOUNT_EVENT_WINDOW / 86400 do
		for _, event in ipairs(store.days[DayOf(now - back * 86400)] or {}) do
			local time = tonumber(event:match("^(%d+)~"))
			if time and now - time < ACCOUNT_EVENT_WINDOW and event:sub(-#suffix):lower() == suffix then
				return true
			end
		end
	end
	return false
end

local function RecordAccount(kind, name, sign)
	if not AlreadyNoted(kind, name, sign) then
		Record(kind, name, sign, "b")
	end
end

local function CheckSocial()
	socialPending = nil
	if not socialReady or not store then
		return
	end
	local char = CharStore()
	local friends = ReadFriends()
	if Usable(friends, char.friends) then
		if char.friends then
			DiffSets(char.friends, friends, function(name, sign)
				Record("friend", name, sign, "c")
			end)
		end
		char.friends = friends
	end
	local bnet = ReadBNetFriends()
	if Usable(bnet, char.bnet) then
		if char.bnet then
			DiffSets(char.bnet, bnet, function(name, sign)
				RecordAccount("friend", name, sign)
			end)
		end
		char.bnet = bnet
	end
	local guild, guildRealm = ReadGuild()
	if guild then
		if char.guild and char.guild ~= guild then
			if char.guild ~= "" then
				Record("guild", char.guild, "-")
			end
			if guild ~= "" then
				Record("guild", guild, "+")
			end
		end
		char.guild = guild
		-- Guilde actuelle de chaque personnage, aussi dans le fichier de compte (lu par le site
		-- Histoire : PolypodeHistoireChar n'est jamais envoyé) : { name, realm }, "" = sans guilde.
		store.guilds = store.guilds or {}
		store.guilds[ns.CharKey()] = guild ~= "" and { name = guild, realm = guildRealm } or ""
	end
	local clubs = ReadClubs()
	if Usable(clubs, char.clubs) then
		if char.clubs then
			for id, club in pairs(clubs) do
				if not char.clubs[id] then
					if club.b then
						RecordAccount("club", club.name, "+")
					else
						Record("club", club.name, "+", "c")
					end
				end
			end
			for id, club in pairs(char.clubs) do
				if not clubs[id] then
					if club.b then
						RecordAccount("club", club.name, "-")
					else
						Record("club", club.name, "-", "c")
					end
				end
			end
		end
		char.clubs = clubs
	end
end

-- Race de chaque personnage (1.36.0), dans le fichier de compte pour le site Histoire (onglet
-- Grille : l'armurerie de Blizzard ne connaît pas les bas niveaux) : { file, id, name } de
-- UnitRace (fichier, numéro, nom traduit ; les Éolides de WoW Forever n'ont pas toujours de fichier).
local function RecordRace()
	local name, file, id = UnitRace("player")
	if not name or Secret(name) then
		return
	end
	store.races = store.races or {}
	store.races[ns.CharKey()] = { file = file, id = id, name = name }
end

-- Temps de jeu du jeu (/played, 1.41.0), dans le fichier de compte pour la fiche d'un personnage du
-- site Histoire : playtimes[clé] = { total = secondes, at = heure du relevé }, le plus récent gardé.
-- Sources : TIME_PLAYED_MSG du personnage joué (demandé à la connexion par Polypode Data, ou /played
-- tapé) et relevés de Polypode Data pour tous les personnages du roster (clé « Prénom Nom » sur
-- Forever). Rien n'est demandé au serveur ici.
local PLAYTIME_DELAY = 15 -- secondes après l'entrée dans le monde : relevés de Data synchronisés
local ownPlayed, ownPlayedAt
local function KeepPlaytime(key, total, at)
	total, at = tonumber(total), tonumber(at)
	if not total or not at then
		return
	end
	store.playtimes = store.playtimes or {}
	local known = store.playtimes[key]
	if type(known) ~= "table" or (tonumber(known.at) or 0) < at then
		store.playtimes[key] = { total = total, at = at }
	end
end

local function RecordPlaytimes()
	if P.GetCharacterData then
		for key in pairs(P.db and P.db.roster or {}) do
			local identity = P.GetCharacterData(key, "I")
			if identity then
				KeepPlaytime(ns.Identity(key), identity.p, identity.pa)
			end
		end
	end
	if ownPlayed then
		-- Personnage joué : relevé avancé jusqu'à maintenant.
		local now = GetServerTime()
		KeepPlaytime(ns.CharKey(), ownPlayed + math.max(0, now - ownPlayedAt), now)
	end
end

-- Liste d'addons confiée par Polypode Profil (1.37.0, « Envoyer au site Histoire ») : chaîne au
-- format du site, rangée dans le fichier de compte (addonShares[clé] = { at, text }) que
-- l'utilitaire d'envoi transmet au site Histoire. Copie dans PolypodeHistoireChar.addonShare,
-- remise à chaque entrée dans le monde : un autre client de multibox qui quitte après celui-ci
-- réécrit le fichier de compte sans elle.
local ADDON_SHARE_MAX = 300 * 1024
local function KeepAddonShare()
	local own = PolypodeHistoireChar and PolypodeHistoireChar.addonShare
	if type(own) ~= "table" or type(own.text) ~= "string" then
		return
	end
	store.addonShares = store.addonShares or {}
	local key = ns.CharKey()
	local known = store.addonShares[key]
	if type(known) ~= "table" or (tonumber(known.at) or 0) < (tonumber(own.at) or 0) then
		store.addonShares[key] = { at = own.at, text = own.text }
	end
end

-- Appelée par Polypode Profil : vrai si la liste est gardée (envoyée au prochain /reload ou à la
-- fermeture du jeu, par l'utilitaire d'envoi).
function P.HistoireAddonShare(text)
	if not store or type(text) ~= "string" or text == "" or #text > ADDON_SHARE_MAX then
		return false
	end
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	PolypodeHistoireChar.addonShare = { at = GetServerTime(), text = text }
	KeepAddonShare()
	return true
end

-- COMPÉTENCES (WoW Forever, 1.38.0) : crochetage, Défense et armes du personnage joué, par C_SkillInfo ;
-- { [skillID] = « id~niveau~max~nom » }, nil ailleurs. PolypodeHistoireChar.skills garde les dernières
-- valeurs connues : un groupe replié dans l'onglet « Compétences » du jeu disparaît de la liste.
-- Lues par Guilde.lua (chronique de guilde) ; paliers de crochetage notés au journal, première
-- lecture = référence.
local WEAPON_CATEGORY, DEFENSE_SKILL, LOCKPICKING_SKILL = 6, 95, 633
local SKILL_STEP = 75
local skillsPending

function ns.ReadSkills()
	local api = C_SkillInfo
	if (select(4, GetBuildInfo()) or 0) >= 100000 or not (api and api.GetNumSkillLines and api.GetSkillLineInfo) then
		return nil
	end
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	local skills = PolypodeHistoireChar.skills or {}
	PolypodeHistoireChar.skills = skills
	local function Note(info)
		if type(info) ~= "table" or info.isHeader or Secret(info.rank) or Secret(info.name)
			or (info.rank or 0) <= 0 or (info.maxRank or 0) <= 0 then
			return
		end
		if info.skillLineCategoryID == WEAPON_CATEGORY or info.skillID == DEFENSE_SKILL
			or info.skillID == LOCKPICKING_SKILL then
			skills[info.skillID] = table.concat({ info.skillID, info.rank, info.maxRank, Clean(info.name) }, SEP)
		end
	end
	-- D'abord par numéro (groupe replié), puis la liste.
	for id in pairs(skills) do
		local ok, info = pcall(api.GetSkillLineInfoByID or api.GetSkillLineInfo, id)
		if ok and type(info) == "table" and info.skillID == id then
			Note(info)
		end
	end
	for index = 1, api.GetNumSkillLines() or 0 do
		Note(api.GetSkillLineInfo(index))
	end
	return skills
end

local function CheckSkills()
	skillsPending = nil
	local ok, skills = pcall(ns.ReadSkills)
	local line = ok and skills and skills[LOCKPICKING_SKILL]
	if not line then
		return
	end
	local _, rank, _, name = strsplit(SEP, line)
	rank = tonumber(rank) or 0
	local known = PolypodeHistoireChar.lockpicking
	PolypodeHistoireChar.lockpicking = math.max(known or 0, rank)
	local step = math.floor(rank / SKILL_STEP)
	if known and step > math.floor(known / SKILL_STEP) then
		Record("skl", LOCKPICKING_SKILL, step * SKILL_STEP, name)
	end
end

local function ScheduleSkills()
	if not skillsPending then
		skillsPending = true
		C_Timer.After(2, CheckSkills)
	end
end

local function ScheduleSocial()
	if socialReady and not socialPending then
		socialPending = true
		C_Timer.After(2, CheckSocial)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
for _, event in ipairs({ "PLAYER_LEVEL_UP", "ACHIEVEMENT_EARNED", "PLAYER_EQUIPMENT_CHANGED",
	"PLAYER_AVG_ITEM_LEVEL_UPDATE", "GROUP_ROSTER_UPDATE", "ENCOUNTER_END", "SCENARIO_COMPLETED",
	"CHALLENGE_MODE_COMPLETED", "SCENARIO_UPDATE", "SCENARIO_CRITERIA_UPDATE", "NEW_TOY_ADDED", "NEW_MOUNT_ADDED",
	"NEW_PET_ADDED", "NEW_RECIPE_LEARNED", "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "FACTION_STANDING_CHANGED", "FRIENDLIST_UPDATE",
	"BN_FRIEND_LIST_SIZE_CHANGED", "PLAYER_GUILD_UPDATE", "CLUB_ADDED", "CLUB_REMOVED", "CHAT_MSG_SYSTEM",
	"SKILL_LINES_CHANGED", "TIME_PLAYED_MSG" }) do
	if not C_EventUtils or not C_EventUtils.IsEventValid or C_EventUtils.IsEventValid(event) then
		events:RegisterEvent(event)
	end
end
events:SetScript("OnEvent", function(_, event, ...)
	if event == "ADDON_LOADED" then
		if ... == "Polypode_Histoire" then
			PolypodeHistoireData = PolypodeHistoireData or {}
			store = PolypodeHistoireData
			store.format = FORMAT
			store.days = store.days or {}
			store.ilvl = store.ilvl or {}
			store.guilds = store.guilds or {}
			store.races = store.races or {}
			store.deleted = store.deleted or {}
			-- Traces de retrait trop anciennes (ou illisibles) oubliées.
			local oldest = GetServerTime() - DELETED_KEEP
			for text, mark in pairs(store.deleted) do
				local at = type(mark) == "string" and tonumber(mark:match("^[DR]:(%d+)$"))
				if not at or at < oldest then
					store.deleted[text] = nil
				end
			end
			Reindex()
		end
		return
	end
	if not store then
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then
		local isLogin, isReload = ...
		recipeReadyAt = GetServerTime() + RECIPE_LOGIN_QUIET
		if isLogin then
			OnLogin()
			C_Timer.After(5, SeedReputations)
			C_Timer.After(SOCIAL_DELAY, function()
				socialReady = true
				CheckSocial()
			end)
			if size >= ns.WARN_SIZE then
				C_Timer.After(10, function()
					UIErrorsFrame:AddMessage(string.format(L["Polypode Histoire : journal de %.1f Mo, pensez à "
						.. "l'exporter (/poly histoire)."], size / 1048576), 1, 0.5, 0)
				end)
			end
		end
		CheckTeams(true)
		RecordRace()
		KeepAddonShare()
		C_Timer.After(PLAYTIME_DELAY, RecordPlaytimes)
		C_Timer.After(ILVL_DELAY, CheckItemLevel)
		ScheduleSkills()
		UpdateDelveState()
		UpdateVisit(isReload)
		C_Timer.After(5, CollectGuildRun)
	elseif event == "TIME_PLAYED_MSG" then
		local total = ...
		if total and not Secret(total) then
			ownPlayed, ownPlayedAt = total, GetServerTime()
		end
	elseif event == "PLAYER_LOGOUT" then
		RecordPlaytimes()
		if not reloading and not loggedOut then
			OnLogout()
		end
	elseif event == "CHAT_MSG_SYSTEM" then
		-- « <instance> a été réinitialisé. » : l'instance quittée est perdue, donjon fait en partie
		local message = ...
		if left and INSTANCE_RESET_SUCCESS and message and not Secret(message)
			and message == INSTANCE_RESET_SUCCESS:format(left.name) then
			FlushLeft()
		end
	elseif event == "PLAYER_LEVEL_UP" then
		Record("lvl", (...))
	elseif event == "ACHIEVEMENT_EARNED" then
		local achievementID, alreadyEarned = ...
		if achievementID and not alreadyEarned then
			Record("ach", achievementID)
		end
	elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_AVG_ITEM_LEVEL_UPDATE" then
		if not ilvlPending then
			ilvlPending = true
			C_Timer.After(ILVL_DELAY, CheckItemLevel)
		end
	elseif event == "GROUP_ROSTER_UPDATE" then
		if not groupPending then
			groupPending = true
			C_Timer.After(GROUP_MERGE_DELAY, function()
				CheckTeams(false)
				CollectGuildRun()
			end)
		end
	elseif event == "ENCOUNTER_END" then
		OnEncounterEnd(...)
	elseif event == "SCENARIO_COMPLETED" then
		OnScenarioCompleted()
	elseif event == "SCENARIO_UPDATE" or event == "SCENARIO_CRITERIA_UPDATE" then
		UpdateDelveState()
	elseif event == "NEW_TOY_ADDED" then
		OnToyAdded(...)
	elseif event == "NEW_MOUNT_ADDED" then
		OnMountAdded(...)
	elseif event == "NEW_PET_ADDED" then
		OnPetAdded(...)
	elseif event == "NEW_RECIPE_LEARNED" then
		OnRecipeLearned(...)
	elseif event == "MAJOR_FACTION_RENOWN_LEVEL_CHANGED" then
		OnRenownChanged(...)
	elseif event == "FACTION_STANDING_CHANGED" then
		OnFactionStandingChanged(...)
	elseif event == "FRIENDLIST_UPDATE" or event == "BN_FRIEND_LIST_SIZE_CHANGED" or event == "PLAYER_GUILD_UPDATE"
		or event == "CLUB_ADDED" or event == "CLUB_REMOVED" then
		ScheduleSocial()
	elseif event == "CHALLENGE_MODE_COMPLETED" then
		OnChallengeCompleted()
	elseif event == "SKILL_LINES_CHANGED" then
		ScheduleSkills()
	end
end)
