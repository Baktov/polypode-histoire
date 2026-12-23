-- Polypode Histoire: Guilde — relevé de la guilde pour la chronique de guilde du site Histoire

local _, ns = ...
local P = Polypode -- dépendance obligatoire (## Dependencies: Polypode), chargée avant nous
local L = ns.L

-- CHRONIQUE DE GUILDE (1.30.0 ; essais 1.29.x) : sauf si le joueur le refuse (1.31.0 : partage
-- actif par défaut ; case « Partager les événements de ma guilde » des options, sous-catégorie
-- Histoire de Polypode, aussi au clic droit sur le bouton Histoire, et /poly guilde partage ;
-- PolypodeHistoireDB.shareGuild = false pour refuser), l'addon relève ce que le jeu montre à tout
-- membre de sa guilde et le range dans PolypodeHistoireData.guildChronicle[clé de guilde], envoyé
-- au site avec le journal. Le site réunit les relevés de tous les joueurs de la guilde sans doublon
-- (empreintes, rapprochement à l'heure près) et en tire la chronique ; l'addon ne fait que relever.
-- Rien n'est échangé entre clients ni noté au journal des personnages.
--   log      = { "années~mois~jours~heures~type~joueur1~joueur2~grade" } : journal des membres tel
--              que lu (temps écoulé depuis l'événement, à la lecture `at`), du plus ancien au plus récent ;
--   news     = { [empreinte] = "AAAA-MM-JJ~type~qui~numéro~quoi" } : nouvelles de guilde, cumulées
--              (le jeu n'en garde qu'une semaine), oubliées après NEWS_KEEP ;
--   calendar = { "numéro~AAAA-MM-JJ HH:MM~genre~type~titre" } : sorties et annonces à venir ;
--   motd, motdAt = message du jour et heure où ce texte a été vu la première fois ;
--   members  = { "nom-royaume~race~classe~niveau~grade~rang~métier1~métier2" } : liste des membres
--              (race et métiers par C_Club, sans le niveau des métiers, non fiable) ;
--   legacy   = { [nom-royaume] = points } : points d'Héritage (WoW Forever, 1.33.0) des personnages
--              de ce joueur dans la guilde, relevés quand ils sont joués (renom de la faction
--              LEGACY_FACTION, le chiffre de la fenêtre « Héritage »), illisibles pour les autres.
--   skills   = { [nom-royaume] = { "numéro~niveau~max~nom" } } : crochetage, Défense et armes (WoW
--              Forever, 1.38.0) des personnages de ce joueur, comme legacy (ns.ReadSkills, Journal.lua).
-- Vue « Guilde » de la fenêtre (1.39.0, GuildeVue.lua) : montre ces relevés dans le jeu, avec un
-- historique que le jeu ne donne pas (guildHistory[clé], voir HISTORIQUE). Partage refusé : tout est
-- rangé dans PolypodeHistoireChar (fichier du personnage, jamais envoyé au site) au lieu de
-- PolypodeHistoireData (fichier de compte, envoyé en entier par l'utilitaire du site).
-- Lecture : demandes au jeu (Request), puis lecture WAIT secondes plus tard (Collect), 15 s après
-- l'entrée dans le monde puis toutes les PERIOD secondes. Toute lecture est protégée (Try, pcall) :
-- une fonction absente (WoW Forever) laisse sa rubrique vide. Valeurs secrètes jamais lues.

local WAIT = 8
local FIRST_DELAY = 15
local PERIOD = 15 * 60
local NEWS_KEEP = 40 * 86400
local IS_RETAIL = (select(4, GetBuildInfo()) or 0) >= 100000
local LEGACY_FACTION = 2802 -- LegacyConsts.LEGACY_REWARD_TRACK_FACTION_ID (WoW Forever)

local function Say(text, r, g, b)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Polypode Histoire|r : " .. text, r or 1, g or 1, b or 1)
	end
end

-- Valeur lisible et sûre pour le fichier : ni valeur secrète, ni ~, |, saut de ligne.
local function Text(value)
	if value == nil then
		return ""
	end
	if issecretvalue and issecretvalue(value) then
		return ""
	end
	return (tostring(value):gsub("[\r\n|~]", " "))
end

local function Join(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = Text((select(i, ...)))
	end
	return table.concat(parts, "~")
end

-- Appelle fn(...) si elle existe ; renvoie ok, résultats (ok faux : absente ou erreur).
local function Try(fn, ...)
	if type(fn) ~= "function" then
		return false, "absent"
	end
	return pcall(fn, ...)
end

-- Partage actif par défaut (1.31.0) : seul un refus explicite (false) le coupe.
local function IsSharing()
	return not (PolypodeHistoireDB and PolypodeHistoireDB.shareGuild == false)
end

-- Guilde du personnage joué : nom, royaume (WoW Forever : nil, le royaume y est celui de la couche),
-- grade ; nil hors guilde ou nom pas encore connu.
local function CurrentGuild()
	if not (IsInGuild and IsInGuild()) then
		return nil
	end
	local ok, name, rankName, _, realm = Try(GetGuildInfo, "player")
	if not ok or not name or name == "" or (issecretvalue and issecretvalue(name)) then
		return nil
	end
	if IS_RETAIL then
		realm = realm or GetRealmName()
	else
		realm = nil
	end
	return name, realm, rankName
end

local function GuildKey(name, realm)
	return realm and (name .. "@" .. realm) or name
end

local function Request()
	Try(C_GuildInfo and C_GuildInfo.GuildRoster or GuildRoster)
	Try(QueryGuildEventLog)
	Try(C_GuildInfo and C_GuildInfo.QueryGuildNews)
	-- Comme l'onglet Nouvelles de Blizzard (GuildNews.lua) : la liste n'est remplie qu'après le tri.
	Try(QueryGuildNews)
	Try(GuildNewsSort, 0)
	Try(C_Calendar and C_Calendar.OpenCalendar)
end

local function ReadEventLog()
	local lines = {}
	local ok, count = Try(GetNumGuildEvents)
	if not (ok and type(count) == "number") then
		return lines
	end
	for i = 1, count do
		-- type, joueur 1, joueur 2, grade, puis années, mois, jours, heures écoulés depuis.
		local okInfo, kind, p1, p2, rank, y, m, d, h = Try(GetGuildEventInfo, i)
		if okInfo and kind then
			lines[#lines + 1] = Join(y, m, d, h, kind, p1, p2, rank)
		end
	end
	return lines
end

-- Nom d'une nouvelle : texte entre crochets d'un lien d'objet, sinon le texte.
local function NewsWhat(text)
	if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then
		return ""
	end
	return text:match("%[(.-)%]") or text
end

local function ReadNews(news, now)
	local ok, count = Try(GetNumGuildNews)
	if ok and type(count) == "number" then
		for i = 1, count do
			local okInfo, info = Try(C_GuildInfo and C_GuildInfo.GetGuildNewsInfo, i)
			if okInfo and type(info) == "table" and not info.isHeader and info.year then
				-- Année comptée depuis 2000, jour et mois depuis 0 (GuildUtil.lua de Blizzard).
				local day = string.format("%04d-%02d-%02d", info.year + 2000, (info.month or 0) + 1, (info.day or 0) + 1)
				local key = Join(day, info.newsType, info.whoText, info.newsDataID)
				news[key] = Join(day, info.newsType, info.whoText, info.newsDataID, NewsWhat(info.whatText))
			end
		end
	end
	-- Nouvelles trop anciennes oubliées (date du texte).
	local oldest = date("%Y-%m-%d", now - NEWS_KEEP)
	for key, line in pairs(news) do
		if type(line) ~= "string" or line:sub(1, 10) < oldest then
			news[key] = nil
		end
	end
end

local function ReadCalendar()
	local lines = {}
	local calendar = C_Calendar
	local ok, count = Try(calendar and calendar.GetNumGuildEvents)
	if not (ok and type(count) == "number") then
		return lines
	end
	for i = 1, count do
		local okInfo, info = Try(calendar.GetGuildEventInfo, i)
		if okInfo and type(info) == "table" and info.eventID then
			lines[#lines + 1] = Join(info.eventID, string.format("%04d-%02d-%02d %02d:%02d", info.year or 0,
				info.month or 0, info.monthDay or 0, info.hour or 0, info.minute or 0), info.eventType,
				info.calendarType, info.title)
		end
	end
	return lines
end

-- Race et métiers des membres, par leur identifiant (liste de la communauté de guilde).
local function ClubInfoByGuid()
	local byGuid = {}
	local club = C_Club
	local okId, clubId = Try(club and club.GetGuildClubId)
	if not (okId and clubId) then
		return byGuid
	end
	local okList, members = Try(club.GetClubMembers, clubId)
	if not (okList and type(members) == "table") then
		return byGuid
	end
	for _, memberId in ipairs(members) do
		local okInfo, info = Try(club.GetMemberInfo, clubId, memberId)
		if okInfo and type(info) == "table" and info.guid and not (issecretvalue and issecretvalue(info.guid)) then
			byGuid[info.guid] = info
		end
	end
	return byGuid
end

-- Nom « nom-royaume » du personnage joué dans la liste des membres (nil s'il n'y est pas encore).
local function RosterNameOfPlayer()
	local me = UnitGUID and UnitGUID("player")
	local ok, total = Try(GetNumGuildMembers)
	if not (me and ok and type(total) == "number") or (issecretvalue and issecretvalue(me)) then
		return nil
	end
	for i = 1, total do
		local okInfo, name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, guid = Try(GetGuildRosterInfo, i)
		if okInfo and name and guid == me then
			return name
		end
	end
	return nil
end

-- Points d'Héritage du personnage joué (WoW Forever) ; nil ailleurs ou si illisibles.
local function ReadLegacy()
	if IS_RETAIL then
		return nil
	end
	local factions = C_MajorFactions
	local ok, level = Try(factions and factions.GetCurrentRenownLevel, LEGACY_FACTION)
	if ok and type(level) == "number" and not (issecretvalue and issecretvalue(level)) then
		return level
	end
	return nil
end

local function ReadMembers()
	local lines = {}
	local ok, total = Try(GetNumGuildMembers)
	if not (ok and type(total) == "number") then
		return lines
	end
	local club = ClubInfoByGuid()
	for i = 1, total do
		local okInfo, name, rankName, rankIndex, level, _, _, _, _, _, _, class, _, _, _, _, _, guid =
			Try(GetGuildRosterInfo, i)
		if okInfo and name then
			local info = guid and club[guid] or {}
			-- Race : nom dans la langue du jeu (1.30.1), sinon son numéro.
			local race = info.race
			if race then
				local okRace, raceInfo = Try(C_CreatureInfo and C_CreatureInfo.GetRaceInfo, race)
				if okRace and type(raceInfo) == "table" and raceInfo.raceName then
					race = raceInfo.raceName
				end
			end
			lines[#lines + 1] = Join(name, race, class, level, rankName, rankIndex,
				info.profession1Name, info.profession2Name)
		end
	end
	return lines
end

-- HISTORIQUE (1.39.0) : ce que le jeu ne garde pas, relevé jour après jour pour la vue « Guilde ».
-- guildHistory[clé] = {
--   days  = { ["AAAA-MM-JJ"] = "heure~grade~somme des niveaux~membres~grade~..." } : résumé du jour
--           (dernier relevé), oublié après DAYS_KEEP ;
--   facts = { ["niveau~nom~60"] = "heure~niveau d'avant~écart", ["metier~nom~Couture"] = "heure~~écart" } :
--           changements vus entre deux listes des membres (écart : secondes entre les deux, donc
--           précision de l'heure), oubliés après FACTS_KEEP }.
-- Référence dans PolypodeHistoireChar (écrit par le seul client de ce personnage) ; avec le partage,
-- recopié dans PolypodeHistoireData, commun aux personnages du compte, et réuni à chaque connexion
-- (MergeHistory) : un autre client qui quitte en dernier réécrit le fichier de compte.
local DAYS_KEEP = 730 * 86400
local FACTS_KEEP = 90 * 86400

-- Table des relevés de guilde : fichier de compte, ou celui du personnage si le partage est refusé.
local function ChronicleStore()
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	local root = IsSharing() and PolypodeHistoireData or PolypodeHistoireChar
	root.guildChronicle = root.guildChronicle or {}
	return root.guildChronicle
end

local function History(root, key)
	root.guildHistory = root.guildHistory or {}
	local history = root.guildHistory[key] or {}
	root.guildHistory[key] = history
	history.days, history.facts = history.days or {}, history.facts or {}
	return history
end

-- Historiques à compléter : celui du personnage, et le commun si le partage est actif.
local function Histories(key)
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	local list = { History(PolypodeHistoireChar, key) }
	if IsSharing() then
		list[2] = History(PolypodeHistoireData, key)
	end
	return list
end

local function StampOf(text)
	return type(text) == "string" and tonumber(text:match("^(%d+)")) or 0
end

-- Ajoute source à dest : jour, relevé le plus récent ; changement, première fois où il a été vu.
local function MergeInto(dest, source)
	for day, line in pairs(source.days or {}) do
		if StampOf(line) > StampOf(dest.days[day]) then
			dest.days[day] = line
		end
	end
	for key, line in pairs(source.facts or {}) do
		if not dest.facts[key] or StampOf(line) < StampOf(dest.facts[key]) then
			dest.facts[key] = line
		end
	end
end

local function MergeHistory()
	if not (IsSharing() and PolypodeHistoireData and PolypodeHistoireChar) then
		return
	end
	for key, history in pairs(PolypodeHistoireChar.guildHistory or {}) do
		MergeInto(History(PolypodeHistoireData, key), history)
	end
end

local function MemberParts(line)
	local name, _, _, level, rank, _, prof1, prof2 = strsplit("~", line)
	return name, tonumber(level) or 0, rank or "", prof1 or "", prof2 or ""
end

-- Compare la liste des membres à la précédente (old, lue à oldAt) et note le résumé du jour.
local function NoteHistory(key, old, oldAt, members, now)
	local histories = Histories(key)
	local before, anyProfession = {}, false
	for _, line in ipairs(old or {}) do
		local name, level, _, prof1, prof2 = MemberParts(line)
		before[name] = { level = level, prof1 = prof1, prof2 = prof2 }
		anyProfession = anyProfession or prof1 ~= "" or prof2 ~= ""
	end
	local gap = math.max(0, now - (tonumber(oldAt) or now))
	local function Fact(kind, name, what, from)
		local factKey = Join(kind, name, what)
		for _, history in ipairs(histories) do
			history.facts[factKey] = history.facts[factKey] or Join(now, from, gap)
		end
	end
	local ranks, order = {}, {}
	for _, line in ipairs(members) do
		local name, level, rank, prof1, prof2 = MemberParts(line)
		local known = before[name]
		if known and level > known.level and known.level > 0 then
			Fact("niveau", name, level, known.level)
		end
		-- Métiers absents de toute la liste précédente : pas encore donnés par le jeu, rien à comparer.
		if known and anyProfession then
			for _, profession in ipairs({ prof1, prof2 }) do
				if profession ~= "" and profession ~= known.prof1 and profession ~= known.prof2 then
					Fact("metier", name, profession)
				end
			end
		end
		if level > 0 then
			if not ranks[rank] then
				ranks[rank] = { 0, 0 }
				order[#order + 1] = rank
			end
			ranks[rank][1], ranks[rank][2] = ranks[rank][1] + level, ranks[rank][2] + 1
		end
	end
	local parts = { tostring(now) }
	for _, rank in ipairs(order) do
		parts[#parts + 1] = Join(rank, ranks[rank][1], ranks[rank][2])
	end
	local today, oldestDay = date("%Y-%m-%d", now), date("%Y-%m-%d", now - DAYS_KEEP)
	for _, history in ipairs(histories) do
		if #order > 0 then
			history.days[today] = table.concat(parts, "~")
		end
		for day in pairs(history.days) do
			if day < oldestDay then
				history.days[day] = nil
			end
		end
		for factKey, line in pairs(history.facts) do
			if StampOf(line) < now - FACTS_KEEP then
				history.facts[factKey] = nil
			end
		end
	end
end

-- Pour la vue « Guilde » : guildes relevées { [clé] = { entry, history } } (celles du fichier de
-- compte, ou du personnage si le partage est refusé), et clé de la guilde du personnage joué.
function ns.GuildRecords()
	local list = {}
	local root = IsSharing() and PolypodeHistoireData or PolypodeHistoireChar
	for key, entry in pairs(root and root.guildChronicle or {}) do
		if type(entry) == "table" and entry.members then
			list[key] = { entry = entry, history = root.guildHistory and root.guildHistory[key] or {} }
		end
	end
	return list
end

function ns.CurrentGuildKey()
	local name, realm = CurrentGuild()
	return name and GuildKey(name, realm)
end

-- Lit tout et le range dans le relevé de la guilde ; verbose : résumé dans la discussion.
local function Collect(verbose)
	local name, realm, rankName = CurrentGuild()
	if not name or not PolypodeHistoireData then
		return
	end
	local now = GetServerTime()
	local all = ChronicleStore()
	local key = GuildKey(name, realm)
	local entry = all[key] or {}
	all[key] = entry
	local previousAt = entry.at
	entry.name, entry.realm, entry.game = name, realm, IS_RETAIL and "retail" or "forever"
	entry.at, entry.by, entry.rank = now, ns.CharKey and ns.CharKey() or nil, Text(rankName)
	-- Une rubrique vide à la lecture (données pas encore arrivées) ne remplace pas la précédente.
	local log = ReadEventLog()
	if #log > 0 or not entry.log then
		entry.log = log
	end
	entry.news = entry.news or {}
	ReadNews(entry.news, now)
	entry.calendar = ReadCalendar()
	local members = ReadMembers()
	if #members > 0 then
		NoteHistory(key, entry.members, previousAt, members, now)
	end
	if #members > 0 or not entry.members then
		entry.members = members
	end
	local legacy = ReadLegacy()
	local okSkills, skills = Try(ns.ReadSkills)
	skills = okSkills and skills and next(skills) and skills or nil
	local me = (legacy or skills) and RosterNameOfPlayer()
	if me and legacy then
		entry.legacy = entry.legacy or {}
		entry.legacy[me] = legacy
	end
	if me and skills then
		local lines = {}
		for _, line in pairs(skills) do
			lines[#lines + 1] = line
		end
		table.sort(lines)
		entry.skills = entry.skills or {}
		entry.skills[me] = lines
	end
	local okMotd, motd = Try(GetGuildRosterMOTD)
	if okMotd and type(motd) == "string" then
		motd = Text(motd)
		if motd ~= entry.motd then
			entry.motd, entry.motdAt = motd, now
		end
	end
	if ns.RefreshGuild then
		ns.RefreshGuild()
	end
	if verbose then
		local newsCount = 0
		for _ in pairs(entry.news) do
			newsCount = newsCount + 1
		end
		Say(L["guilde %s : %d membres, %d lignes du journal des membres, %d nouvelles, %d au calendrier."]:format(
			name, #entry.members, #entry.log, newsCount, #entry.calendar), 0.4, 1, 0.4)
	end
end

-- En combat, GetGuildRosterMOTD est bloquée par le jeu (taint.log du 2026-12-09, WoW Forever) :
-- relevé reporté à la fin du combat (PLAYER_REGEN_ENABLED), une seule fois même s'il est demandé plusieurs fois.
local function InCombat()
	return InCombatLockdown and InCombatLockdown()
end

local combatWait = CreateFrame("Frame")
local pendingAfterCombat -- fonction à lancer à la fin du combat
combatWait:SetScript("OnEvent", function(self)
	self:UnregisterEvent("PLAYER_REGEN_ENABLED")
	local fn = pendingAfterCombat
	pendingAfterCombat = nil
	if fn then
		fn()
	end
end)
local function AfterCombat(fn)
	pendingAfterCombat = fn
	combatWait:RegisterEvent("PLAYER_REGEN_ENABLED")
end

local reading = false
local function Read(verbose)
	if reading or not CurrentGuild() then
		return
	end
	if InCombat() then
		AfterCombat(function()
			Read(verbose)
		end)
		return
	end
	reading = true
	Request()
	local function Finish()
		if InCombat() then
			AfterCombat(Finish)
			return
		end
		reading = false
		local ok, err = pcall(Collect, verbose)
		if not ok then
			P.Debug("Histoire Guilde : " .. tostring(err))
		end
	end
	C_Timer.After(WAIT, Finish)
end

local function SetSharing(on)
	PolypodeHistoireDB = PolypodeHistoireDB or {}
	if IsSharing() == on then
		return
	end
	PolypodeHistoireDB.shareGuild = on
	PolypodeHistoireChar = PolypodeHistoireChar or {}
	if on then
		PolypodeHistoireChar.guildChronicle = nil
		MergeHistory()
		Say(L["partage des événements de guilde activé."], 0.4, 1, 0.4)
	else
		-- Plus rien n'est envoyé : relevés retirés du fichier de compte (envoyé au site) ; celui de la
		-- guilde du personnage joué est gardé dans son propre fichier, pour la vue « Guilde ».
		if PolypodeHistoireData then
			local key = ns.CurrentGuildKey()
			local entry = key and PolypodeHistoireData.guildChronicle and PolypodeHistoireData.guildChronicle[key]
			PolypodeHistoireChar.guildChronicle = entry and { [key] = entry } or nil
			local history = key and PolypodeHistoireData.guildHistory and PolypodeHistoireData.guildHistory[key]
			if history then
				MergeInto(History(PolypodeHistoireChar, key), history)
			end
			PolypodeHistoireData.guildChronicle, PolypodeHistoireData.guildHistory = nil, nil
		end
		Say(L["partage des événements de guilde désactivé : relevés gardés sur ce PC, plus rien n'est envoyé au site."], 1, 0.82, 0)
	end
	Read(on)
end

function ns.GuildCommand(args)
	local word = args and args[1] and args[1]:lower() or ""
	if word == "partage" or word == "share" then
		local value = args[2] and args[2]:lower()
		if value == "non" or value == "off" or value == "no" then
			SetSharing(false)
		elseif value == "oui" or value == "on" or value == "yes" then
			SetSharing(true)
		else
			SetSharing(not IsSharing())
		end
		return
	end
	if not CurrentGuild() then
		Say(L["pas dans une guilde."])
		return
	end
	Say(L["lecture des données de guilde (%d s)..."]:format(WAIT))
	Read(true)
end

-- SORTIES DE GUILDE (1.34.0) : donjon ou raid fait avec au moins RUN_MIN_MEMBERS membres de la
-- guilde (le joueur compris). Journal.lua suit la visite de l'instance (boss tués, fin) et appelle
-- ns.GuildRunCollect (membres présents, réunis pendant la visite : arrivée, changement du groupe,
-- chaque boss) et ns.NoteGuildRun (à chaque boss tué et à la fin). Une ligne par visite, réécrite à
-- chaque fois, dans le relevé de la guilde :
--   runs = { [début~instance] = "début~dernier boss~instance~difficulté~genre~état~boss tués~boss~
--            joueurs du groupe~membre1,membre2,..." } ; état « fin » (donjon ou raid terminé, clé M+)
--            ou « partiel » ; membres au nom de la liste des membres ; oubliées après RUN_KEEP.
-- Rien n'est noté sans boss tué.
local RUN_MIN_MEMBERS = 2
local RUN_KEEP = 40 * 86400

local function Secret(value)
	return issecretvalue and issecretvalue(value)
end

-- Membres de la guilde présents dans le groupe ajoutés à set ({ [nom de la liste des membres] = true }).
function ns.GuildRunCollect(set)
	if not (CurrentGuild() and IsInGroup and IsInGroup()) then
		return
	end
	local byGuid = {}
	local ok, total = Try(GetNumGuildMembers)
	if ok and type(total) == "number" then
		for i = 1, total do
			local okInfo, name, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, guid = Try(GetGuildRosterInfo, i)
			if okInfo and name and guid and not Secret(name) and not Secret(guid) then
				byGuid[guid] = name
			end
		end
	end
	local units = { "player" }
	local prefix = IsInRaid() and "raid" or "party"
	for i = 1, GetNumGroupMembers() do
		units[#units + 1] = prefix .. i
	end
	for _, unit in ipairs(units) do
		local okGuid, guid = Try(UnitGUID, unit)
		if okGuid and guid and not Secret(guid) then
			local name = byGuid[guid]
			if not name then
				-- Liste des membres pas encore reçue : nom du personnage s'il est de la guilde.
				local okIn, inGuild = Try(UnitIsInMyGuild, unit)
				if okIn and inGuild and not Secret(inGuild) then
					local okName, unitName = Try(GetUnitName, unit, true)
					name = okName and unitName and not Secret(unitName) and unitName or nil
				end
			end
			if name then
				set[name] = true
			end
		end
	end
end

-- Ligne de la sortie run = { key, start, last, name, difficulty, kind, done, killed, total, members }
-- (members : set gardé par Journal.lua avec la visite), si assez de membres et au moins un boss.
function ns.NoteGuildRun(run)
	if not PolypodeHistoireData or (run.killed or 0) == 0 then
		return
	end
	local name, realm = CurrentGuild()
	if not name then
		return
	end
	ns.GuildRunCollect(run.members)
	local list = {}
	for member in pairs(run.members) do
		list[#list + 1] = Text(member):gsub(",", " ")
	end
	if #list < RUN_MIN_MEMBERS then
		return
	end
	table.sort(list)
	run.size = math.max(run.size or 0, GetNumGroupMembers())
	local all = ChronicleStore()
	local key = GuildKey(name, realm)
	-- Relevé pas encore lu (Collect) : créé sans heure de lecture, complété par Collect.
	local entry = all[key] or { name = name, realm = realm, game = IS_RETAIL and "retail" or "forever" }
	all[key] = entry
	entry.runs = entry.runs or {}
	entry.runs[run.key] = Join(run.start, run.last, run.name, run.difficulty, run.kind, run.done and "fin" or "partiel",
		run.killed, run.total, run.size, table.concat(list, ","))
	local oldest = GetServerTime() - RUN_KEEP
	for k, line in pairs(entry.runs) do
		if type(line) ~= "string" or (tonumber(line:match("^(%d+)")) or 0) < oldest then
			entry.runs[k] = nil
		end
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event, isLogin, isReload)
	if event == "PLAYER_LOGOUT" then
		-- Dernière lecture sans nouvelle demande (données déjà reçues).
		pcall(Collect, false)
	elseif isLogin or isReload then
		if PolypodeHistoireData then
			PolypodeHistoireData.guildTest = nil -- rapport des essais 1.29.x, plus utilisé
		end
		if PolypodeHistoireDB then
			PolypodeHistoireDB.shareGuildNotified = nil -- avertissement de la 1.31.0, retiré en 1.31.1
		end
		MergeHistory()
		C_Timer.After(FIRST_DELAY, function()
			Read(false)
		end)
		if not events.ticker then
			events.ticker = C_Timer.NewTicker(PERIOD, function()
				Read(false)
			end)
		end
	end
end)

-- Options (1.31.0) : sous-catégorie « Histoire » des options de Polypode (créées à son PLAYER_LOGIN),
-- case du partage ; aussi dans la petite fenêtre du clic droit sur le bouton Histoire (ns.optionsPopup).
local function BuildOptions()
	if ns.optionsPopup or not (Settings and Settings.RegisterProxySetting and Settings.CreateCheckbox) then
		return
	end
	local category
	if P.optionsCategory and Settings.RegisterVerticalLayoutSubcategory then
		category = Settings.RegisterVerticalLayoutSubcategory(P.optionsCategory, L["Histoire"])
	elseif Settings.RegisterVerticalLayoutCategory then
		category = Settings.RegisterVerticalLayoutCategory(L["Polypode Histoire"])
		Settings.RegisterAddOnCategory(category)
	end
	if not category then
		return
	end
	local setting = Settings.RegisterProxySetting(category, "POLYPODE_HISTOIRE_SHAREGUILD", Settings.VarType.Boolean,
		L["Partager les événements de ma guilde"], true, IsSharing, function(value)
			SetSharing(value and true or false)
		end)
	local tooltip = L["Chronique de guilde du site Histoire : arrivées, départs, grades, nouvelles de guilde, "
		.. "calendrier, message du jour, sorties en donjon et raid, niveaux et métiers des membres, visibles des "
		.. "seuls joueurs qui ont un "
		.. "personnage dans la guilde. Décochée : rien n'est envoyé au site ; les relevés restent sur ce PC, pour la "
		.. "vue « Guilde » de la fenêtre Histoire."]
	Settings.CreateCheckbox(category, setting, tooltip)
	ns.optionsPopup = { key = "Polypode_Histoire", title = L["Polypode Histoire"], category = category,
		items = { { kind = "check", setting = setting, tooltip = tooltip } } }
end

events:RegisterEvent("PLAYER_LOGIN")
events:HookScript("OnEvent", function(_, event)
	if event == "PLAYER_LOGIN" then
		C_Timer.After(0, BuildOptions) -- après Polypode, qui crée P.optionsCategory à son PLAYER_LOGIN
	end
end)

if P.RegisterSlashCommand then
	ns.OnLanguageApplied(function()
		P.RegisterSlashCommand("guilde", ns.GuildCommand,
			L["chronique de guilde : état et lecture ; « partage » active ou coupe le partage"])
		P.RegisterSlashCommand("guild", ns.GuildCommand) -- alias anglais, sans aide
	end)
end
