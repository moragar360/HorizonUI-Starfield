// Unit tests for preset dedupe, the shared preset-name character set, and the
// single file-version header. No game, no CommonLibSF.
// Build: g++ -std=c++20 -Wall -Wextra -I src tests/preset_list_test.cpp -o test_scratch/preset_list_test

#include "hz_addr_probe.h"
#include "hz_msg_match.h"
#include "hz_rx_queue.h"
#include "hz_version.h"
#include "preset_dedupe.h"

#include <chrono>
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <fstream>
#include <iostream>
#include <string>
#include <vector>

namespace HZF {
inline const char* kVersion = "0.43.5.0";
}
#include "hz_ini_diff.h"
#include "hz_preset_apply.h"   // r7 (S-4): the real PresetToUser

namespace {

int g_fails = 0;

void Expect(bool a_ok, const char* a_what)
{
	if (a_ok) return;
	std::cerr << "FAIL: " << a_what << "\n";
	++g_fails;
}

void ExpectEq(const std::string& a_got, const std::string& a_want, const char* a_what)
{
	if (a_got == a_want) return;
	std::cerr << "FAIL: " << a_what << "\n  got:  [" << a_got << "]\n  want: [" << a_want << "]\n";
	++g_fails;
}

hzpreset::Candidate C(const char* a_id, bool a_user, const char* a_name, const char* a_file, const char* a_body, std::int64_t a_mtime)
{
	hzpreset::Candidate c;
	c.id = a_id;
	c.user = a_user;
	c.name = a_name;
	c.fileName = a_file;
	c.contentKey = a_body;
	c.mtime = a_mtime;
	return c;
}

} // namespace

int main()
{
	using namespace hzpreset;

	Expect(std::string(HZ_FILE_VERSION_STR) == "0.44.3.2", "file version string");
	// 2026-11-28: the file version is 0.44.3.2. The previous check still asked
	// for 0.43.5, which is the settings schema (HZF::kVersion), not these macros.
	// The schema check below stays 0.43.5.0. These four numbers must match the string.
	Expect(HZ_FILE_VERSION_MAJOR == 0 && HZ_FILE_VERSION_MINOR == 44 && HZ_FILE_VERSION_PATCH == 3 && HZ_FILE_VERSION_BUILD == 2, "file version numbers");
	Expect(HZ_COMMS_MSG_LOG == 0, "verbose reaction trace is off for this release");
	Expect(HZ_HUD_MSG_CAPTURE == 0, "unfiltered HUD capture is off for this release");
	Expect(HzFileVersionOk("0.43.1.0"), "4-part version ok");
	Expect(!HzFileVersionOk("0.42.0"), "3-part version is not the file version");
	Expect(!HzFileVersionOk("v0.42.0.6"), "leading v is not accepted");
	Expect(!HzFileVersionOk("0.42.0.6 "), "trailing space rejected");

	{
		const auto en = hzmsg::English();
		auto hit = [&](const char* text, const hzmsg::Templates& phrases) { return hzmsg::Match(text, phrases); };
		auto ok = [&](const hzmsg::Hit& h, const char* kind, const char* sub, const char* name, const char* value, char tier, const char* what) {
			if (!h.ok || h.kind != kind || h.sub != sub || h.name != name || h.value != value || h.tier != tier) {
				std::cerr << "FAIL: " << what << "\n  got: ok=" << h.ok << " " << h.kind << "/" << h.sub
					<< " name=[" << h.name << "] value=[" << h.value << "] tier=" << h.tier << "\n";
				++g_fails;
				return;
			}
			std::cout << "ok  " << what << " -> " << kind << "/" << sub << " [" << value << "]\n";
		};
		auto miss = [&](const char* text, const hzmsg::Templates& phrases, const char* what) {
			const auto h = hit(text, phrases);
			if (h.ok) {
				std::cerr << "FAIL: " << what << " matched " << h.kind << "/" << h.sub << " [" << h.name << "]\n";
				++g_fails;
				return;
			}
			std::cout << "ok  miss " << what << "\n";
		};
		ok(hit("Sam Coe liked that.", en), "reaction", "liked", "Sam Coe", "LIKED", 'C', "Sam Coe liked that");
		ok(hit("SAM COE LIKED THAT.", en), "reaction", "liked", "SAM COE", "LIKED", 'C', "upper case liked");
		ok(hit("Sam Coe loved that.", en), "reaction", "loved", "Sam Coe", "LOVED", 'C', "loved");
		ok(hit("Sam Coe disliked that.", en), "reaction", "disliked", "Sam Coe", "DISLIKED", 'C', "disliked is not liked");
		ok(hit("Sam Coe hated that.", en), "reaction", "hated", "Sam Coe", "HATED", 'C', "hated");
		ok(hit("Sam Coe likes that", en), "reaction", "liked", "Sam Coe", "LIKED", 'C', "present likes");
		ok(hit("  Sam Coe liked that.  ", en), "reaction", "liked", "Sam Coe", "LIKED", 'C', "trimmed reaction");
		miss("I liked that.", en, "pronoun");
		miss("No one liked that.", en, "no one");
		miss("Dr. liked that.", en, "bare title");
		miss("Added.", en, "loot line");
		miss("", en, "empty");
		miss(" cured.", en, "empty affliction name");
		miss("<Alias=TextReplacementRefAlias> gained.", en, "unresolved alias");
		miss("Sam Coe lik", en, "cut-off reaction");
		auto de = en;
		de.likes = "das gefiel.";
		de.dislikes = "das missfiel.";
		ok(hit("Sam Coe das gefiel.", de), "reaction", "liked", "Sam Coe", "LIKED", 'A', "localized likes suffix");
		miss("Sam Coe liked that.", de, "English likes is not used once the GMST differs");
		miss("Sam Coe likes that.", de, "present tense stays English-only");
		auto mixed = en;
		mixed.dislikes = "mochte das nicht.";
		ok(hit("Sam Coe mochte das nicht.", mixed), "reaction", "disliked", "Sam Coe", "DISLIKED", 'A', "localized dislikes");
		miss("Sam Coe disliked that.", mixed, "English liked does not claim a disliked line");
		ok(hit("This individual is busy.", en), "unavailable", "busy", "", "BUSY", 'C', "busy");
		auto busy = en;
		busy.busy = "Esta persona esta ocupada.";
		ok(hit("Esta persona esta ocupada.", busy), "unavailable", "busy", "", "BUSY", 'A', "localized busy");
		ok(hit("Contusions cured.", en), "medical", "cured", "Contusions", "CURED", 'C', "cured");
		ok(hit("Prognosis improved (Contusions).", en), "medical", "improved", "Contusions", "IMPROVED", 'C', "prognosis");
		ok(hit("Severity improved (Poisoning).", en), "medical", "severity", "Poisoning", "LESS SEVERE", 'C', "severity");
		ok(hit("Attempted to cure Burns.", en), "medical", "attempted", "Burns", "ATTEMPTED", 'C', "attempted");
		ok(hit("Fractured Limb gained.", en), "medical", "gained", "Fractured Limb", "GAINED", 'C', "gained");
		ok(hit("Lung Damage became worse.", en), "medical", "worse", "Lung Damage", "WORSE", 'C', "worse");
		ok(hit("500 credits have been sent home to your parents.", en), "credits", "kid", "", "-500", 'C', "kid stuff 500");
		ok(hit("1,500 credits have been sent home to your parents.", en), "credits", "kid", "", "-1500", 'C', "kid stuff 1500");
		miss("about 500 credits have been sent home to your parents.", en, "junk before the amount");
		ok(hit("Andreja is now following you.", en), "crew", "follow", "Andreja", "FOLLOWING", 'C', "following");
		ok(hit("Andreja is no longer following you.", en), "crew", "unfollow", "Andreja", "FOLLOWING", 'C', "unfollow");
		ok(hit("Andreja is no longer your Active Companion", en), "crew", "uncompanion", "Andreja", "COMPANION", 'C', "uncompanion without a period");
		ok(hit("Andreja is now your Active Companion.", en), "crew", "companion", "Andreja", "COMPANION", 'C', "companion");
		ok(hit("Andreja is available to be your Companion", en), "crew", "companion-available", "Andreja", "AVAILABLE", 'C', "companion available");
		ok(hit("Andreja is no longer available to be your companion.", en), "crew", "companion-unavailable", "Andreja", "AVAILABLE", 'C', "longer unavailable suffix wins");
		ok(hit("Sarah Morgan considers you a friend.", en), "crew", "friend", "Sarah Morgan", "FRIEND", 'C', "friend");
		ok(hit("Sam Coe is furious with you and will no longer be your companion.", en), "crew", "furious", "Sam Coe", "FURIOUS", 'C', "furious");
		ok(hit("Sam Coe is no longer angry with you.", en), "crew", "calm", "Sam Coe", "CALM", 'C', "calm is not angry");
		ok(hit("Sam Coe is angry with you.", en), "crew", "angry", "Sam Coe", "ANGRY", 'C', "angry");
		ok(hit("Sarah Morgan has already caught you.", en), "unavailable", "caught", "Sarah Morgan", "CAUGHT", 'C', "caught");
		ok(hit("The creature is calmed and cannot respond.", en), "unavailable", "calmed", "Creature", "CALMED", 'C', "creature");
		ok(hit("Sam Coe is calmed and cannot respond.", en), "unavailable", "calmed", "Sam Coe", "CALMED", 'C', "npc calmed");
		ok(hit("You've been caught pickpocketing.", en), "crime", "caught", "", "CAUGHT", 'C', "pickpocket fail");
		ok(hit("The owner caught you stealing.", en), "crime", "takeback", "", "CAUGHT", 'C', "steal take-back");
		ok(hit("THE OWNER CAUGHT YOU STEALING.", en), "crime", "takeback", "", "CAUGHT", 'C', "steal take-back folded");
		ok(hit("You've been caught stealing and the alarm has been raised.", en), "crime", "alarm", "", "ALARM", 'C', "steal alarm");
		ok(hit("You've been caught tampering with a lock.", en), "crime", "lock", "", "CAUGHT", 'C', "lockpick caught");
		ok(hit("You're currently trespassing. Residents will become hostile if you stay.", en), "crime", "trespass", "", "TRESPASS", 'C', "trespass");
		ok(hit("Last witness killed.", en), "crime", "witness", "", "WITNESS", 'C', "witness");
		miss("The owner caught you stealing a cup.", en, "steal take-back is exact");
		miss("caught you stealing", en, "steal fragment is not enough");
		ok(hit("500 bounty added to United Colonies", en), "crime", "bounty-add", "United Colonies", "BOUNTY", 'C', "bounty added");
		ok(hit("1,500 bounty removed from United Colonies", en), "credits", "bounty", "United Colonies", "-1,500", 'C', "bounty paid");
		miss("bounty added to United Colonies", en, "bounty without an amount");
		ok(hit("500 Credits Added.", en), "credits", "gain", "", "+500", 'C', "credits added");
		ok(hit("1,500 Credits Added.", en), "credits", "gain", "", "+1,500", 'C', "credits added grouped");
		ok(hit("1.500 Credits Added.", en), "credits", "gain", "", "+1,500", 'C', "credits added period group");
		ok(hit("1'500 Credits Added.", en), "credits", "gain", "", "+1,500", 'C', "credits added apostrophe group");
		ok(hit("1 500 Credits Added.", en), "credits", "gain", "", "+1,500", 'C', "credits added space group");
		ok(hit(("1" + std::string("\xC2\xA0") + "500 Credits Added.").c_str(), en), "credits", "gain", "", "+1,500", 'C', "credits added NBSP group");
		ok(hit("Credits (500) Added.", en), "credits", "gain", "", "+500", 'C', "credits added paren");
		ok(hit("Credits x500 Added.", en), "credits", "gain", "", "+500", 'C', "credits added times");
		ok(hit("200 Credits Removed.", en), "credits", "loss", "", "-200", 'C', "credits removed");
		ok(hit("Docking fee: -1890 Credits (Cargo, Tariffs, Fuel, Crew)", en), "credits", "loss", "", "-1,890", 'C', "signed credits loss with detail");
		ok(hit("Refund: +500 credits", en), "credits", "gain", "", "+500", 'C', "signed credits gain any case");
		ok(hit("Refund: +500 credits (dock fee)", en), "credits", "gain", "", "+500", 'C', "signed credits gain with a parenthetical");
		ok(hit("+500 Credits.", en), "credits", "gain", "", "+500", 'C', "signed credits with a trailing period");
		ok(hit("+500 Credits!", en), "credits", "gain", "", "+500", 'C', "signed credits with a trailing bang");
		ok(hit("+500 Credits...", en), "credits", "gain", "", "+500", 'C', "signed credits with an ellipsis");
		ok(hit("+500 Credits.\"", en), "credits", "gain", "", "+500", 'C', "signed credits with a closing quote");
		miss("Refund: +500 credits posted", en, "leftover after Credits is not a signed gain");
		miss("-1 Credits Card Removed.", en, "item line after Credits is not a signed loss");
		miss("Only 100 credits!", en, "unsigned amount is not a signed credits line");
		miss("Bring 500 Credits", en, "unsigned Credits sentence stays vanilla");
		miss("Fee: +500x Credits", en, "whole-token amount rejects a trailing x");
		miss("+500.5.5 Credits", en, "whole-token amount rejects a broken decimal");
		miss("Shipment fees: Tariffs Initiated", en, "credits word without an amount stays vanilla");
		miss("Credits Card Added.", en, "other item with Credits in the name");
		miss("Added.", en, "generic added without the Credits name or amount");
		miss("3 Digipick Added.", en, "Digipick added is not credits");
		miss("Digipick (3) Added.", en, "Digipick paren added is not credits");
		miss("12 Ammo Removed.", en, "Ammo removed is not credits");
		miss("Credits Card (2) Added.", en, "Credits Card paren is not credits");
		miss("12.5 Credits Added.", en, "decimal is not a grouped credits amount");
		miss("500 500 Credits Added.", en, "two amounts do not merge");
		{
			const auto kid = hzmsg::MatchTemplate("500 credits have been sent home to your parents.", en.kidTpl);
			Expect(kid.ok && kid.amount == "500", "Kid Stuff template 500");
			if (kid.ok && kid.amount == "500") std::cout << "ok  Kid Stuff template 500\n";
			const auto kid15 = hzmsg::MatchTemplate("1,500 credits have been sent home to your parents.", en.kidTpl);
			Expect(kid15.ok && kid15.amount == "1500", "Kid Stuff template 1500");
			if (kid15.ok && kid15.amount == "1500") std::cout << "ok  Kid Stuff template 1500\n";
			const auto named = hzmsg::MatchTemplate("Sam Coe liked that.", "%s liked that.");
			Expect(named.ok, "percent-s template");
			if (named.ok) std::cout << "ok  percent-s template\n";
			const auto num = hzmsg::MatchTemplate("Pay 40 credits.", "Pay %d credits.");
			Expect(num.ok && num.amount == "40", "percent-d template");
			if (num.ok && num.amount == "40") std::cout << "ok  percent-d template\n";
			const auto frac = hzmsg::MatchTemplate("12.0 credits due.", "%.1f credits due.");
			Expect(!frac.ok, "percent-dot-Nf does not treat a decimal as a grouped amount");
			if (!frac.ok) std::cout << "ok  percent-dot-Nf does not treat a decimal as a grouped amount\n";
			const bool dec = !hzmsg::MatchTemplate("12.5 credits due.", "%.1f credits due.").ok;
			Expect(dec, "12.5 is not 125");
			if (dec) std::cout << "ok  12.5 is not 125\n";
			const auto grouped = hzmsg::MatchTemplate("1.500 credits due.", "%.0f credits due.");
			Expect(grouped.ok && grouped.amount == "1500", "percent-dot-Nf still accepts a 3-digit period group");
			if (grouped.ok && grouped.amount == "1500") std::cout << "ok  percent-dot-Nf still accepts a 3-digit period group\n";
			const auto glob = hzmsg::MatchTemplate("Interest is 250 credits.", "Interest is <Global=Trait_StarterHome_Interest> credits.");
			Expect(glob.ok && glob.amount == "250", "Global wildcard template");
			if (glob.ok && glob.amount == "250") std::cout << "ok  Global wildcard template\n";
			const bool added = !hzmsg::MatchTemplate("Added.", "%.0f credits have been sent home to your parents.").ok;
			Expect(added, "Added. is not Kid Stuff");
			if (added) std::cout << "ok  Added. is not Kid Stuff\n";
			const bool kidDec = !hzmsg::MatchTemplate("12.5 credits have been sent home to your parents.", en.kidTpl).ok;
			Expect(kidDec, "Kid Stuff decimal does not become 125");
			if (kidDec) std::cout << "ok  Kid Stuff decimal does not become 125\n";
		}
		ok(hit("500 credits have been sent home to your parents.", en), "credits", "kid", "", "-500", 'C', "kid stuff still 500 after tokenizer");
		ok(hit("1,500 credits have been sent home to your parents.", en), "credits", "kid", "", "-1500", 'C', "kid stuff still 1500 after tokenizer");
		{
			auto deKid = en;
			deKid.kidTpl = "%.0f Credits wurden nach Hause geschickt.";
			deKid.credits = "Credits wurden nach Hause geschickt.";
			ok(hit("750 Credits wurden nach Hause geschickt.", deKid), "credits", "kid", "", "-750", 'C', "localized Kid Stuff template");
		}
		miss(std::string(201, 'A').c_str(), en, "over the 200 byte cap");
		{
			const auto art = hzmsg::GameNotice("Artifact ETA Removed.");
			ok(art, "game", "notice", "ARTIFACT", "GAME", hzmsg::kTierEnglish, "Artifact ETA Removed. is a Horizon game card");
			const auto path = hzmsg::GameNotice("No direct path seen.");
			ok(path, "game", "notice", "GAME", "GAME", hzmsg::kTierEnglish, "unmatched notice is a generic game card");
			const auto empty = hzmsg::GameNotice("");
			if (empty.ok) {
				std::cerr << "FAIL: empty GameNotice matched\n";
				++g_fails;
			} else std::cout << "ok  miss empty GameNotice\n";
			ok(hzmsg::GameNotice("ARTIFACT"), "game", "notice", "ARTIFACT", "GAME", hzmsg::kTierEnglish, "ARTIFACT is a Horizon game card");
			ok(hzmsg::GameNotice("artifact"), "game", "notice", "ARTIFACT", "GAME", hzmsg::kTierEnglish, "artifact is a Horizon game card");
			ok(hzmsg::GameNotice("An Artifact."), "game", "notice", "ARTIFACT", "GAME", hzmsg::kTierEnglish, "An Artifact. is a Horizon game card");
			ok(hzmsg::GameNotice("Artifactual"), "game", "notice", "ARTIFACT", "GAME", hzmsg::kTierEnglish, "Artifactual is a Horizon game card");
			ok(hzmsg::GameNotice("No artifacts here"), "game", "notice", "ARTIFACT", "GAME", hzmsg::kTierEnglish, "No artifacts here is a Horizon game card");
			ok(hzmsg::GameNotice("Artifakt"), "game", "notice", "GAME", "GAME", hzmsg::kTierEnglish, "Artifakt stays a generic game card");
			if (hzmsg::GameNotice("Artifact\nETA").ok) {
				std::cerr << "FAIL: GameNotice matched a newline\n";
				++g_fails;
			} else std::cout << "ok  miss GameNotice newline\n";
			ok(hzmsg::GameNotice(std::string(201, 'A')), "game", "notice", "GAME", "GAME", hzmsg::kTierEnglish, "GameNotice 201-char is a card");
			if (hzmsg::GameNotice(std::string(257, 'A')).ok) {
				std::cerr << "FAIL: GameNotice matched a 257-char line\n";
				++g_fails;
			} else std::cout << "ok  miss GameNotice 257-char\n";
			const auto cut = hzmsg::Match("Artifact ETA Removed.", en);
			if (cut.ok) {
				std::cerr << "FAIL: Match still claims Artifact ETA Removed.\n";
				++g_fails;
			} else std::cout << "ok  Match still fail-closes Artifact ETA Removed.\n";
		}
		Expect(!hzmsg::UsablePhrase(""), "blank phrase");
		Expect(!hzmsg::UsablePhrase("<ID=123>"), "stub phrase");
		Expect(hzmsg::UsablePhrase("liked that."), "English phrase");
		auto applied = en;
		hzmsg::ApplyPhrase(applied.likes, "<ID=1>");
		Expect(applied.likes == "liked that.", "a stub does not replace English");
		hzmsg::ApplyPhrase(applied.likes, "  das gefiel.  ");
		Expect(applied.likes == "das gefiel.", "a real phrase replaces English");
	}

	{
		std::ifstream in("actionscript/comms/hzc_block.as");
		Expect(static_cast<bool>(in), "hzc_block.as opens");
		std::string as((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		Expect(as.find("if(sub == \"kid\") { return this.hzcLt(\"KID STUFF\"); }") != std::string::npos, "Kid Stuff title is KID STUFF");
		Expect(as.find("SENT HOME") == std::string::npos, "SENT HOME is not a card title");
		Expect(as.find("if(sub == \"bounty\") { return this.hzcLt(\"BOUNTY PAID\"); }") != std::string::npos, "bounty paid title is BOUNTY PAID");
		Expect(as.find("if(sub == \"bounty-add\") { return this.hzcLt(\"BOUNTY\"); }") != std::string::npos, "bounty added title is BOUNTY");
		Expect(as.find("if(sub == \"gain\" || sub == \"bounty-add\")") == std::string::npos, "bounty added is not a green credits gain");
		Expect(as.find("private function hzcCardMatch(kind:String, sub:String, name:String, value:String)") != std::string::npos, "movie matcher takes a DLL payload");
		Expect(as.find("this.hzcCardMatch(kind,sub,name,value)") != std::string::npos, "card draw uses the live matcher");
		Expect(as.find("if(rage >= 0 && rage < HZC_RX_PAIR) { eR.rebound = false; return \"queued\"; }") != std::string::npos, "a rebound merge is one-shot");
		Expect(as.find("this.hzcRxReveal(e0.it)") != std::string::npos, "rebind uncovers the old clip first");
		Expect(as.find("if(kind == \"game\") { return n.length > 0 ? n.toUpperCase() : this.hzcLt(\"GAME\"); }") != std::string::npos,
			"unmatched game cards title GAME or ARTIFACT");
		Expect(as.find("if(sub == \"caught\") { return this.hzcLt(\"PICKPOCKET\"); }") != std::string::npos, "pickpocket crime title is PICKPOCKET");
		Expect(as.find("if(sub == \"takeback\" || sub == \"lock\") { return this.hzcLt(\"CAUGHT\"); }") != std::string::npos, "take-back and lock titles are CAUGHT");
		if (as.find("if(sub == \"kid\") { return this.hzcLt(\"KID STUFF\"); }") != std::string::npos) std::cout << "ok  Kid Stuff title is KID STUFF\n";
		if (as.find("SENT HOME") == std::string::npos) std::cout << "ok  SENT HOME is not a card title\n";
		if (as.find("if(sub == \"bounty\") { return this.hzcLt(\"BOUNTY PAID\"); }") != std::string::npos) std::cout << "ok  bounty paid title is BOUNTY PAID\n";
		if (as.find("if(sub == \"bounty-add\") { return this.hzcLt(\"BOUNTY\"); }") != std::string::npos) std::cout << "ok  bounty added title is BOUNTY\n";
		if (as.find("if(sub == \"gain\" || sub == \"bounty-add\")") == std::string::npos) std::cout << "ok  bounty added is not a green credits gain\n";
	}

	ExpectEq(CleanPresetName("Moragar's Choice"), "Moragar's Choice", "apostrophe stays");
	ExpectEq(CleanPresetName("A=B+C[D]E;F#G\"H\\I|J"), "ABCDEFGHIJ", "same drop set as the HUD");
	ExpectEq(CleanPresetName(std::string("\x01Name\x7f")), "Name", "controls and DEL drop");
	ExpectEq(CleanPresetName("  Hello  "), "Hello", "trim");
	ExpectEq(CleanPresetName("|only|"), "only", "pipe is removed, not turned into a space");
	Expect(std::strchr(kPresetNameDrop, '|') != nullptr, "pipe is in the shared set");
	Expect(std::strchr(kPresetNameDrop, '=') != nullptr && std::strchr(kPresetNameDrop, '+') != nullptr, "equals and plus stay in the set");

	const std::string bodyA =
		"[Preset]\r\nName=Moragar's Choice\r\nVersion=0.42.0\r\n\r\n[Style]\r\nAccentColor=9\r\n";
	const std::string bodyB =
		"[preset]\nName=Moragar's Choice\nVersion=0.41.0\nDescription=older header\n\n[Style]\nAccentColor = 9\n";
	const std::string bodyC =
		"[Preset]\nName=Moragar's Choice\n\n[Style]\nAccentColor=1\n";
	ExpectEq(PresetContentKey(bodyA), PresetContentKey(bodyB), "header and line endings do not count as different settings");
	Expect(PresetContentKey(bodyA) != PresetContentKey(bodyC), "a different setting counts as different");

	Expect(IsInstallerPresetFile(false, "moragars_choice.ini"), "installer file");
	Expect(!IsInstallerPresetFile(false, "HorizonUI.moragars-choice.ini"), "standalone package file");
	Expect(!IsInstallerPresetFile(true, "moragars_choice.ini"), "a saved copy is not the installer file");
	ExpectEq(NormalizePresetName("  Moragar's   Choice\t"), "moragar's choice", "name key folds case and space");
	ExpectEq(NormalizePresetName("Moragar's" "\xC2\xA0" "Choice"), "moragar's choice", "UTF-8 NBSP folds to a space");
	ExpectEq(NormalizePresetName("\xC2\xA0" "Moragar's Choice" "\xC2\xA0"), "moragar's choice", "leading and trailing NBSP fold away");
	ExpectEq(NormalizePresetName("Caf" "\xC3\xA0"), std::string("caf") + "\xC3\xA0", "a-grave stays in the name key");
	Expect(NormalizePresetName("Caf" "\xC3\xA0") != "caf", "a-grave is not dropped");
	Expect(NormalizePresetName("Caf" "\xC3\xA0") != "caf ", "a-grave is not folded into a space");

	{
		std::string cut(47, 'a');
		cut += "\xC3\xA9";
		ExpectEq(CleanPresetName(cut), std::string(47, 'a'), "a 48-byte cut does not keep a split UTF-8 lead");
		std::string fit(46, 'a');
		fit += "\xC3\xA9";
		ExpectEq(CleanPresetName(fit), fit, "a complete UTF-8 character at 48 bytes stays");
		std::string wide(45, 'b');
		wide += "\xF0\x9F\x8C\x8D";
		wide += "Z";
		ExpectEq(CleanPresetName(wide), std::string(45, 'b'), "a 4-byte character that crosses 48 bytes is dropped whole");
		ExpectEq(Utf8Prefix(std::string(46, 'a') + "\xC3\xA9" + "Z", 48), std::string(46, 'a') + "\xC3\xA9", "a character that ends on the cut stays");
		std::string gmst(158, 'a');
		gmst += "\xF0\x9F\x8C\x8D";
		ExpectEq(Utf8Prefix(gmst, 160), std::string(158, 'a'), "a GMST cut of 160 does not split a 4-byte character");
		std::string gmst159(159, 'b');
		gmst159 += "\xF0\x9F\x8C\x8D";
		ExpectEq(Utf8Prefix(gmst159, 160), std::string(159, 'b'), "a GMST cut keeps 159 bytes when a 4-byte character would cross 160");
	}

	{
		struct Note
		{
			char text[257];
			unsigned long long tick;
			bool truncated;
			bool artifact;
		};
		std::deque<Note> q;
		Expect(!hzrx::Enqueue(q, nullptr, 1), "a null HUD line is dropped");
		Expect(!hzrx::Enqueue(q, "", 1), "an empty HUD line is dropped");
		Expect(q.empty(), "a dropped line is not stored");
		Expect(hzrx::Enqueue(q, "Sam Coe liked that.", 10), "the first line is stored");
		Expect(!hzrx::Enqueue(q, "Sam Coe liked that.", 11), "an exact duplicate is dropped");
		Expect(q.size() == 1 && q.front().tick == 10, "the first copy of a duplicate stays");
		const std::string longA(300, 'a');
		const std::string longB = longA + "XYZ";
		std::deque<Note> cut;
		Expect(hzrx::Enqueue(cut, longA.c_str(), 1), "a long line is stored");
		Expect(!hzrx::Enqueue(cut, longB.c_str(), 2), "two lines that truncate to the same 256 bytes dedupe");
		Expect(cut.size() == 1 && std::strlen(cut.front().text) == 256, "the stored line is 256 bytes");
		Expect(std::string(cut.front().text) == std::string(256, 'a'), "the stored line is not split");
		Expect(cut.front().truncated, "Enqueue flags a cut-off notice");
		Expect(!q.front().truncated, "Enqueue does not flag a short notice");
		Expect(hzmsg::GameNotice(cut.front().text).ok, "GameNotice cards the 200-byte prefix");
		Expect(hzmsg::GameNoticeAllowed(cut.front().truncated), "a cut-off notice still gets a GAME card");
		Expect(hzmsg::GameNoticeAllowed(false), "a full notice may get a GAME card");
		Expect(hzmsg::GameNoticeAllowed(true), "the truncation gate allows the GAME card");
		{
			std::deque<Note> snap;
			const std::string prefix(200, 'b');
			Expect(hzrx::Enqueue(snap, prefix.c_str(), 3, 8, true), "a prior snap can pass the cut-off flag");
			Expect(snap.front().truncated && std::strlen(snap.front().text) == 200,
				"a 200-byte snap still flags cut-off");
			Expect(hzmsg::GameNoticeAllowed(snap.front().truncated),
				"a flagged snap still gets a GAME card with an ellipsis");
		}
		{
			const std::string art = std::string(180, 'x') + " Artifact " + std::string(40, 'y');
			std::deque<Note> aq;
			Expect(hzrx::Enqueue(aq, art.c_str(), 4), "an over-long Artifact line is stored");
			Expect(aq.front().artifact, "ARTIFACT is decided from the full source");
			const auto hit = hzmsg::GameNotice(aq.front().text, aq.front().artifact);
			Expect(hit.ok && hit.name == "ARTIFACT", "a cut Artifact line titles ARTIFACT");
		}
		std::deque<Note> cap;
		for (int i = 0; i < 8; ++i) {
			const std::string line = "line " + std::to_string(i);
			Expect(hzrx::Enqueue(cap, line.c_str(), static_cast<unsigned long long>(i)), "a queue slot is stored");
		}
		Expect(hzrx::Enqueue(cap, "line 8", 8), "the ninth line is stored");
		Expect(cap.size() == 8 && std::string(cap.front().text) == "line 1" && std::string(cap.back().text) == "line 8", "the ninth line drops the oldest");
	}

	{
		auto blob = [](std::uint32_t a_format, std::int32_t a_count, const std::vector<std::uint32_t>& a_slots) {
			std::vector<unsigned char> b(hzaddr::kV5HeaderBytes + a_slots.size() * 4u, 0);
			std::memcpy(b.data(), &a_format, sizeof a_format);
			std::memcpy(b.data() + 92, &a_count, sizeof a_count);
			for (std::size_t i = 0; i < a_slots.size(); ++i)
				std::memcpy(b.data() + hzaddr::kV5HeaderBytes + i * 4u, &a_slots[i], sizeof a_slots[i]);
			return b;
		};
		const auto ok = blob(5, 3, { 0x1000u, 0u, 0x20u });
		Expect(hzaddr::V5Slot(ok.data(), ok.size(), 0) == 1, "a non-zero v5 slot resolves");
		Expect(hzaddr::V5Slot(ok.data(), ok.size(), 1) == 0, "a zero v5 slot does not resolve");
		Expect(hzaddr::V5Slot(ok.data(), ok.size(), 2) == 1, "a later non-zero v5 slot resolves");
		Expect(hzaddr::V5Slot(ok.data(), ok.size(), 3) == 0, "an id past the table does not resolve");
		Expect(hzaddr::V5Slot(ok.data(), ok.size(), 938225) == 0, "a high id past a short table does not resolve");
		const auto bad = blob(2, 3, { 0x1000u, 0u, 0x20u });
		Expect(hzaddr::V5Slot(bad.data(), bad.size(), 0) == -1, "a non-v5 table is not used");
		Expect(hzaddr::V5Slot(ok.data(), 10, 0) == -1, "a short image is not used");
		const auto chopped = blob(5, 3, { 0x1000u });
		Expect(hzaddr::V5Slot(chopped.data(), chopped.size(), 0) == -1, "a table that does not fit is not used");
	}

	{
		char buf[201];
		std::string past(199, 'a');
		past += "\xC3\xA9";
		CopyHudText(buf, sizeof(buf), past.c_str());
		ExpectEq(buf, std::string(199, 'a'), "a character past 200 bytes is dropped");
		std::string fit(198, 'a');
		fit += "\xC3\xA9";
		CopyHudText(buf, sizeof(buf), fit.c_str());
		ExpectEq(buf, fit, "a complete character at 200 bytes stays");
		std::string wide(197, 'b');
		wide += "\xF0\x9F\x8C\x8D";
		CopyHudText(buf, sizeof(buf), wide.c_str());
		ExpectEq(buf, std::string(197, 'b'), "a 4-byte character that crosses 200 bytes is dropped");
		CopyHudText(buf, sizeof(buf), "A\x01" "B\x7f" "C");
		ExpectEq(buf, "A B C", "controls and DEL become spaces");
		CopyHudText(buf, sizeof(buf), "Hi\xC3");
		ExpectEq(buf, "Hi", "an incomplete UTF-8 sequence is dropped");
		CopyHudText(buf, 0, "Sam");
		CopyHudText(nullptr, 4, "Sam");
	}

	{
		char card[201];
		Expect(!EllipsizeHud(card, sizeof card, std::string(199, 'a').c_str())
			&& std::strlen(card) == 199, "199 bytes stay uncut");
		Expect(!EllipsizeHud(card, sizeof card, std::string(200, 'b').c_str())
			&& std::strlen(card) == 200, "200 bytes stay uncut");
		Expect(EllipsizeHud(card, sizeof card, std::string(201, 'c').c_str())
			&& std::string(card).size() == 200 && std::string(card).rfind("...") == 197,
			"201 bytes become a 200-byte card with ...");
		Expect(EllipsizeHud(card, sizeof card, std::string(300, 'd').c_str())
			&& std::string(card).size() == 200 && std::string(card).rfind("...") == 197,
			"300 bytes become a 200-byte card with ...");
		std::string wordy = std::string(170, 'w') + " last-word " + std::string(40, 'z');
		Expect(EllipsizeHud(card, sizeof card, wordy.c_str()), "a long spaced line ellipsizes");
		Expect(std::string(card).find("last-word") != std::string::npos
			&& std::string(card).rfind("...") == std::string(card).size() - 3,
			"the cut prefers a word boundary then ...");
		std::string wide(196, 'e');
		wide += "\xC3\xA9";
		wide += std::string(20, 'f');
		Expect(EllipsizeHud(card, sizeof card, wide.c_str()), "a UTF-8 straddle ellipsizes");
		const std::string got(card);
		Expect(got.find("\xC3") == std::string::npos && got.rfind("...") == got.size() - 3,
			"the ellipsis cut does not keep a split UTF-8 lead");
		HudTextSnap s{};
		AssignSnapTruncated(s, std::string(199, 'g').c_str());
		Expect(!s.truncated && std::strlen(s.text) == 199, "snap 199 fits");
		AssignSnapTruncated(s, std::string(200, 'g').c_str());
		Expect(!s.truncated && std::strlen(s.text) == 200, "snap 200 fits");
		AssignSnapTruncated(s, std::string(201, 'g').c_str());
		Expect(!s.truncated && std::strlen(s.text) == 201, "snap 201 fits the 256-byte log copy");
		AssignSnapTruncated(s, std::string(256, 'g').c_str());
		Expect(!s.truncated && std::strlen(s.text) == 256, "snap 256 fits");
		AssignSnapTruncated(s, std::string(300, 'g').c_str());
		Expect(s.truncated && std::strlen(s.text) == 256, "snap 300 is cut at 256 for the log");
		char log[257];
		CopyHudText(log, sizeof log, s.text);
		char card2[201];
		EllipsizeHud(card2, sizeof card2, s.text);
		Expect(std::strlen(log) == 256 && std::string(card2).rfind("...") == 197,
			"the log keeps the 256-byte snap; the card shows ...");
	}

	{
		struct Note
		{
			char text[257];
			unsigned long long tick;
			bool truncated;
			bool artifact;
		};
		auto pairs = [](const char* a_card, const std::string& a_vanilla) {
			const std::string card(a_card);
			if (card == a_vanilla) return true;
			if (card.size() < 3 || card.compare(card.size() - 3, 3, "...") != 0) return false;
			const auto stem = card.substr(0, card.size() - 3);
			return a_vanilla.size() >= stem.size() && a_vanilla.compare(0, stem.size(), stem) == 0;
		};
		auto e2e = [&](const std::string& a_src, bool a_dots, const char* a_what) {
			std::deque<Note> q;
			Expect(hzrx::Enqueue(q, a_src.c_str(), 1), a_what);
			char card[201];
			EllipsizeHud(card, sizeof card, q.front().text);
			if (a_dots) {
				const std::string got(card);
				Expect(got.size() == 200 && got.rfind("...") == got.size() - 3, a_what);
				Expect(pairs(card, a_src), a_what);
			} else {
				ExpectEq(card, a_src, a_what);
				Expect(pairs(card, a_src), a_what);
			}
		};
		e2e(std::string(199, 'a'), false, "Enqueue+Ellipsize 199 stays uncut and pairs");
		e2e(std::string(200, 'b'), false, "Enqueue+Ellipsize 200 stays uncut and pairs");
		e2e(std::string(201, 'c'), true, "Enqueue+Ellipsize 201 ends in ... and pairs");
		e2e(std::string(300, 'd'), true, "Enqueue+Ellipsize 300 ends in ... and pairs");
		e2e(std::string(400, 'e'), true, "Enqueue+Ellipsize 400 ends in ... and pairs");
		std::string wide(196, 'f');
		wide += "\xC3\xA9";
		wide += std::string(20, 'g');
		{
			std::deque<Note> q;
			Expect(hzrx::Enqueue(q, wide.c_str(), 1), "Enqueue keeps a UTF-8 straddle");
			char card[201];
			Expect(EllipsizeHud(card, sizeof card, q.front().text), "Enqueue+Ellipsize UTF-8 ends in ...");
			const std::string got(card);
			Expect(got.rfind("...") == got.size() - 3 && got.find("\xC3") == std::string::npos,
				"Enqueue+Ellipsize UTF-8 does not split a character");
			Expect(pairs(card, wide), "Enqueue+Ellipsize UTF-8 still pairs with the vanilla line");
		}
	}

	const std::string same = PresetContentKey(bodyA);
	const std::string other = PresetContentKey(bodyC);
	std::vector<Drop> drops;

	// Same name, same settings: the loose file is newer, the installer copy stays.
	{
		std::vector<Candidate> items = {
			C("s:moragars_choice.ini", false, "Moragar's Choice", "moragars_choice.ini", same.c_str(), 10),
			C("s:HorizonUI.moragars-choice.ini", false, "moragar's   choice", "HorizonUI.moragars-choice.ini", same.c_str(), 99),
		};
		const auto keep = DedupePresetIndices(items, drops);
		Expect(keep.size() == 1 && keep[0] == 0, "same settings keep the installer copy");
		Expect(drops.size() == 1 && drops[0].line.find("same settings, kept the installer copy") != std::string::npos, "installer reason");
		Expect(drops[0].line.find("s:HorizonUI.moragars-choice.ini") != std::string::npos, "standalone id is the one hidden");
	}

	// Same name, different settings: the newer file wins, even when it is the loose copy.
	{
		std::vector<Candidate> items = {
			C("s:moragars_choice.ini", false, "Moragar's Choice", "moragars_choice.ini", same.c_str(), 10),
			C("s:HorizonUI.moragars-choice.ini", false, "Moragar's Choice", "HorizonUI.moragars-choice.ini", other.c_str(), 50),
		};
		const auto keep = DedupePresetIndices(items, drops);
		Expect(keep.size() == 1 && keep[0] == 1, "different settings keep the newer file");
		Expect(drops.size() == 1 && drops[0].line.find("settings differ, kept the newer file") != std::string::npos, "newer reason");
	}

	// Different settings, same timestamp: installer copy, then the smaller id.
	{
		std::vector<Candidate> items = {
			C("s:HorizonUI.moragars-choice.ini", false, "Moragar's Choice", "HorizonUI.moragars-choice.ini", other.c_str(), 7),
			C("s:moragars_choice.ini", false, "Moragar's Choice", "moragars_choice.ini", same.c_str(), 7),
		};
		const auto keep = DedupePresetIndices(items, drops);
		Expect(keep.size() == 1 && keep[0] == 1, "time tie keeps the installer copy");
		Expect(drops[0].line.find("kept the installer copy") != std::string::npos, "time-tie installer reason");
	}

	// A saved preset that reuses a shipped name stays, even when the settings match.
	{
		std::vector<Candidate> items = {
			C("s:moragars_choice.ini", false, "Moragar's Choice", "moragars_choice.ini", same.c_str(), 10),
			C("u:moragars_choice.ini", true, "Moragar's Choice", "moragars_choice.ini", same.c_str(), 80),
			C("u:my_preset.ini", true, "My preset", "my_preset.ini", other.c_str(), 80),
		};
		const auto keep = DedupePresetIndices(items, drops);
		Expect(keep.size() == 3 && keep[0] == 0 && keep[1] == 1 && keep[2] == 2, "saved presets stay beside the shipped name");
		Expect(drops.empty(), "a saved copy is not a shipped duplicate");
	}

	// The review case: after a mod update the shipped file is newer, and the player's saved
	// preset has the same name but different settings. The saved preset must stay listable.
	{
		std::vector<Candidate> items = {
			C("s:moragars_choice.ini", false, "Moragar's Choice", "moragars_choice.ini", same.c_str(), 500),
			C("s:HorizonUI.moragars-choice.ini", false, "Moragar's Choice", "HorizonUI.moragars-choice.ini", same.c_str(), 400),
			C("u:my_look.ini", true, "Moragar's Choice", "my_look.ini", other.c_str(), 20),
		};
		const auto keep = DedupePresetIndices(items, drops);
		Expect(keep.size() == 2 && keep[0] == 0 && keep[1] == 2, "newer shipped file does not hide a different saved preset");
		Expect(drops.size() == 1 && drops[0].line.find("u:") == std::string::npos, "the hide log does not name a saved preset");
		Expect(drops[0].line.find("s:HorizonUI.moragars-choice.ini") != std::string::npos, "the loose shipped copy is the one hidden");
	}

	// Two saved presets with one name are both shown. Dedupe does not apply to presets\\user.
	{
		std::vector<Candidate> items = {
			C("u:one.ini", true, "Moragar's Choice", "one.ini", same.c_str(), 10),
			C("u:two.ini", true, "Moragar's Choice", "two.ini", other.c_str(), 90),
		};
		const auto keep = DedupePresetIndices(items, drops);
		Expect(keep.size() == 2 && keep[0] == 0 && keep[1] == 1 && drops.empty(), "saved presets are never hidden from each other");
	}

	// A non-breaking space does not split one shipped name into two list rows.
	{
		std::vector<Candidate> items = {
			C("s:moragars_choice.ini", false, "Moragar's Choice", "moragars_choice.ini", same.c_str(), 10),
			C("s:HorizonUI.moragars-choice.ini", false, "Moragar's" "\xC2\xA0" "Choice", "HorizonUI.moragars-choice.ini", same.c_str(), 99),
		};
		const auto keep = DedupePresetIndices(items, drops);
		Expect(keep.size() == 1 && keep[0] == 0, "NBSP still matches the shipped name");
	}

	{
		std::ifstream in("res/HorizonUI.rc.in");
		Expect(static_cast<bool>(in), "version resource template opens");
		std::string rc((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		Expect(rc.find("#include \"hz_version.h\"") != std::string::npos, "resource includes the version header");
		Expect(rc.find("FILEVERSION HZ_FILE_VERSION_MAJOR") != std::string::npos, "file version uses the header");
		Expect(rc.find("PRODUCTVERSION HZ_FILE_VERSION_MAJOR") != std::string::npos, "product version uses the header");
		Expect(rc.find("VALUE \"FileVersion\", HZ_FILE_VERSION_STR") != std::string::npos, "file version string uses the header");
		Expect(rc.find("VALUE \"ProductVersion\", HZ_FILE_VERSION_STR") != std::string::npos, "product version string uses the header");
		Expect(rc.find("0.42.0.3") == std::string::npos, "old file version is gone");
		Expect(rc.find(", 3") == std::string::npos && rc.find(".3\"") == std::string::npos, "build number is not typed in the resource");
	}

	{
		std::ifstream in("src/hz_ini_diff.h");
		Expect(static_cast<bool>(in), "hz_ini_diff.h opens");
		std::string hdr((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		Expect(hdr.find("#include <cstdlib>") != std::string::npos, "hz_ini_diff.h includes cstdlib");
		Expect(hdr.find("#include <cctype>") != std::string::npos, "hz_ini_diff.h includes cctype");
	}

	{
		std::ifstream in("src/main.cpp");
		Expect(static_cast<bool>(in), "main.cpp opens");
		std::string src((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		const auto load = src.find("SFSE_PLUGIN_LOAD");
		Expect(load != std::string::npos, "plugin load function is present");
		Expect(src.find("REX::INFO(\"HorizonUI {} loaded\", HZ::DllFileVersion());", load) != std::string::npos, "load line prints DllFileVersion");
		Expect(src.find("HorizonUI 0.42.0 loaded") == std::string::npos, "load line is not a typed schema version");
		Expect(src.find("inline const char* kVersion = \"0.43.5.0\"") != std::string::npos, "settings schema is 0.43.5.0");
		Expect(src.find("\n#include \"hz_ini_diff.h\"") != std::string::npos, "F11 save uses the shared Diff header");
		{
			const auto inc = src.find("\n#include \"hz_ini_diff.h\"");
			const auto lastNs = src.rfind("namespace HZ", inc);
			const auto lastClose = src.rfind("\n}", inc);
			Expect(inc != std::string::npos && lastClose > lastNs, "hz_ini_diff.h is included at file scope, not inside namespace HZ");
		}
		Expect(src.find("Diff(a_full, Defaults(a_p), user, o)") != std::string::npos, "SaveFromHud still runs through Diff");
		Expect(src.find("ReadExistingOrEmpty(a_p.user, user)") != std::string::npos,
			"SaveFromHud reads user.ini with the skip-write guard");
		Expect(src.find("MsglogPatchSaveIni(std::move(saveIni))") != std::string::npos,
			"F11 Save replaces [MessageLog] with live DLL settings before Diff");
		Expect(src.find("ShowHUDMessageEvent sink registered (address id 86800)") != std::string::npos, "sink registration is logged");
		Expect(src.find("ShowHUDMessageEvent sink failed:") != std::string::npos, "sink failure is logged");
		Expect(src.find("hud message: text=") != std::string::npos, "matching HUD text is logged");
		Expect(src.find("A missing address id still hard-exits.") != std::string::npos, "a missing address id is documented as a hard exit");
		Expect(src.find("SEH does not catch that lookup.") != std::string::npos, "SEH does not catch a missing address id");
		Expect(src.find("RegisterSink is address id 123821.") != std::string::npos, "the sink comment names RegisterSink id 123821");
		const auto post = src.rfind("kPostDataLoad", load);
		Expect(post != std::string::npos, "post-data-load handler is present");
		const auto postCall = src.find("RegisterShowHUDMessageSink();", post);
		Expect(postCall != std::string::npos && postCall < load, "sink is registered after data load");
		const auto loadEnd = src.find("return true;", load);
		Expect(loadEnd != std::string::npos, "plugin load returns");
		Expect(src.substr(load, loadEnd - load).find("RegisterShowHUDMessageSink") == std::string::npos, "sink is not registered at plugin load");
		Expect(src.find("a_out->truncated = HzCopyRaw(") != std::string::npos,
			"the SEH snap assigns truncated from HzCopyRaw");
		Expect(src.find("char text[257];") != std::string::npos, "the SEH snap holds 256 bytes for the log");
		Expect(src.find("if (hit.ok && n.truncated)") != std::string::npos,
			"a cut reaction is not shown as a reaction card");
		Expect(src.find("if (n.truncated)") == std::string::npos
			&& src.find("hzpreset::EllipsizeHud(show, sizeof show, n.text)") != std::string::npos,
			"EllipsizeHud always runs on the queued text");
		Expect(src.find("void HzRxEnqueue(const char* a_text, bool a_truncated") != std::string::npos, "the sink thread only enqueues");
		Expect(src.find("std::lock_guard<std::mutex> lock(g_rxMu);") != std::string::npos, "the reaction queue is mutex locked");
		Expect(src.find("kRxQueueMax") != std::string::npos, "the reaction queue is bounded");
		Expect(src.find("HasMember(\"hzcCardPush\")") != std::string::npos, "Poll invokes hzcCardPush only when the movie defines it");
		Expect(src.find("kRxQueueMax = 8") != std::string::npos, "the HUD message queue holds 8");
		Expect(src.find("hzrx::Enqueue(g_rxQ, a_text, GetTickCount64(), kRxQueueMax, a_truncated)") != std::string::npos, "the HUD queue uses the shared policy");
		Expect(src.find("hud gmst: address id {} does not resolve, English fallback") != std::string::npos, "a missing settings id is logged and skipped");
		Expect(src.find("hud form: address id {} does not resolve") != std::string::npos, "a missing form id is logged and skipped");
		Expect(src.find("if (g_iniDebug) REX::INFO(\"hud gmst: address id {} does not resolve, English fallback\"") != std::string::npos, "the settings id line is behind Debug");
		Expect(src.find("if (g_iniDebug) REX::INFO(\"hud form: address id {} does not resolve\"") != std::string::npos, "the form id line is behind Debug");
		Expect(src.find("if (g_iniDebug) REX::INFO(\"hud address:") != std::string::npos, "the address line is behind Debug");
		Expect(src.find("if (get(\"debug\", v) && v == \"1\") g_iniDebug = true;") != std::string::npos, "Debug=1 is the only debug gate");
		{
			const auto prep = src.find("void HzMsgPrepare()");
			const auto prepEnd = src.find("static std::string HzCrossName()", prep);
			Expect(prep != std::string::npos && prepEnd > prep, "the address reads are bounded");
			const auto body = src.substr(prep, prepEnd - prep);
			Expect(body.find("g_addrBytes.clear();") == std::string::npos
				&& body.find("g_addrBytes.shrink_to_fit();") == std::string::npos,
				"the versionlib image stays after prepare so later slot lookups work");
		}
		{
			std::vector<unsigned char> img(96 + 63413ull * 4u, 0);
			const std::uint32_t fmt = 5;
			std::memcpy(img.data(), &fmt, 4);
			const std::int32_t count = 63413;
			std::memcpy(img.data() + 92, &count, 4);
			const std::uint32_t off = 0x100;
			std::memcpy(img.data() + 96 + 63412ull * 4u, &off, 4);
			Expect(hzaddr::V5Slot(img.data(), img.size(), 63412ull) == 1,
				"address lookup works on a loaded v5 image");
			Expect(hzaddr::AddrSlotReady(1, img.size()), "a loaded v5 image is ready");
			img.clear();
			img.shrink_to_fit();
			Expect(hzaddr::V5Slot(img.data(), img.size(), 63412ull) == -1,
				"a freed address image fails a later slot lookup");
			Expect(!hzaddr::AddrSlotReady(1, img.size()),
				"state 1 with a freed buffer is not ready");
			Expect(hzaddr::EngineZeroMiss(0, 1, 1, 1) == 63412ull, "a zero location id names 63412");
			Expect(hzaddr::EngineZeroMiss(1, 0, 1, 1) == 883588ull, "a zero save-manager id names 883588");
			Expect(hzaddr::EngineZeroMiss(1, 1, 0, 1) == 937673ull, "a zero calendar id names 937673");
			Expect(hzaddr::EngineZeroMiss(1, 1, 1, 0) == 922868ull, "a zero player id names 922868");
		}
		{
			const auto fill = src.find("static void HzGmstFillCall");
			const auto fillEnd = src.find("struct HzFormRaw", fill);
			Expect(fill != std::string::npos && fillEnd > fill, "the settings read is bounded");
			const auto body = src.substr(fill, fillEnd - fill);
			const auto probe = body.find("HzAddrSlot");
			const auto call = body.find("GetSingleton()");
			Expect(probe != std::string::npos && call != std::string::npos && probe < call, "settings are not read until the address resolves");
		}
		{
			const auto fill = src.find("static void HzFormFillCall");
			const auto fillEnd = src.find("#if defined(_MSC_VER)", fill);
			Expect(fill != std::string::npos && fillEnd > fill, "the form read is bounded");
			const auto body = src.substr(fill, fillEnd - fill);
			const auto probe = body.find("HzAddrSlot");
			const auto call = body.find("LookupByID(id)");
			Expect(probe != std::string::npos && call != std::string::npos && probe < call, "forms are not looked up until the address resolves");
		}
		Expect(src.find("hud capture: text=") != std::string::npos, "the unfiltered capture line is present");
		Expect(src.find("RE::ID::GameSettingCollection::Singleton.id() == 0") != std::string::npos, "a zero settings address id is not called");
		Expect(src.find("RE::ID::TESForm::LookupByID.id() == 0") != std::string::npos, "a zero form lookup id is not called");
		Expect(src.find("HzCopySetting(col, \"sStealTakeBack\"") != std::string::npos, "sStealTakeBack is loaded");
		Expect(src.find("HzCopySetting(col, \"sStealAttack\"") != std::string::npos, "sStealAttack is loaded");
		Expect(src.find("HzCopySetting(col, \"sLockpickingCaught\"") != std::string::npos, "sLockpickingCaught is loaded");
		Expect(src.find("HzCopySetting(col, \"sTrespassing\"") != std::string::npos, "sTrespassing is loaded");
		Expect(src.find("HzCopySetting(col, \"sWitnessKilled\"") != std::string::npos, "sWitnessKilled is loaded");
		Expect(src.find("HzCopySetting(col, \"sAddCrimeGold\"") != std::string::npos, "sAddCrimeGold is loaded");
		Expect(src.find("HzCopySetting(col, \"sRemoveCrimeGold\"") != std::string::npos, "sRemoveCrimeGold is loaded");
		Expect(src.find("HzCopySetting(col, \"sAddItemtoInventory\"") != std::string::npos, "sAddItemtoInventory is loaded");
		Expect(src.find("HzCopySetting(col, \"sRemoveItemfromInventory\"") != std::string::npos, "sRemoveItemfromInventory is loaded");
		Expect(src.find("LookupByID(0x0000000F)") != std::string::npos, "Credits form 0xF is looked up through the guarded path");
		Expect(src.find("TESPickpocketFailedEvent") == std::string::npos, "pickpocket event sink stays out");
		Expect(src.find("PlayerCrimeGoldEvent") == std::string::npos, "crime-gold event sink stays out");
		Expect(src.find("TESContainerChangedEvent") == std::string::npos, "container-changed event sink stays out");
		Expect(src.find("crew card: path=dll-match") != std::string::npos, "crew cards log their DLL path");
		Expect(src.find("hzmsg::Match(") != std::string::npos, "classification runs through the pure matcher");
		Expect(src.find("comms reaction: {} | messages visible={} | dialogue={}") != std::string::npos, "each reaction logs one status");
		Expect(src.find("void CommsRxPoll(ULONGLONG) {}") == std::string::npos, "the reaction drain is not compiled out");
		Expect(src.find("void CommsDbgPoll(ULONGLONG) {}") != std::string::npos, "the verbose poll is the only empty stub");
		Expect(src.find("std::atomic<bool> g_hudMsgReadWarned{false};") != std::string::npos, "the sink warning flag is atomic");
		Expect(src.find("constexpr ULONGLONG kRxMaxAge = 3000;") != std::string::npos, "a queued reaction expires after 3 s");
		Expect(src.find("a_now - n.tick > kRxMaxAge") != std::string::npos, "Poll drops a note older than 3 s");
		{
			const auto cap = src.find("REX::INFO(\"hud capture: text=");
			const auto capGate = src.rfind("#if HZ_HUD_MSG_CAPTURE", cap);
			const auto capEnd = src.find("#endif", cap);
			const auto push = src.find("HzRxEnqueue(snap.text, snap.truncated)", capEnd);
			Expect(cap != std::string::npos && capGate != std::string::npos && capEnd != std::string::npos && push != std::string::npos, "the capture line is gated and the enqueue is not");
			Expect(capGate < cap && cap < capEnd && push > capEnd, "only the capture line is behind its flag");
			const auto hud = src.find("REX::INFO(\"hud message: text=");
			const auto gate = src.rfind("#if HZ_COMMS_MSG_LOG", hud);
			const auto endGate = src.find("#endif", hud);
			Expect(hud != std::string::npos && gate != std::string::npos && endGate != std::string::npos && gate < hud && hud < endGate, "the verbose HUD line stays behind its own flag");
			const auto drain = src.find("void CommsRxPoll(ULONGLONG a_now)");
			const auto dbg = src.find("void CommsDbgPoll(ULONGLONG a_now)", drain);
			Expect(drain != std::string::npos && dbg != std::string::npos && drain < dbg, "Poll stays compiled ahead of the verbose stub");
			const auto proc = src.find("ProcessEvent(const RE::ShowHUDMessageEvent&");
			const auto procEnd = src.find("g_hudMsgSink", proc);
			Expect(proc != std::string::npos && procEnd > proc, "the sink method is bounded");
			const auto body = src.substr(proc, procEnd - proc);
			Expect(body.find("GetSetting") == std::string::npos, "the sink does not read a setting");
			Expect(body.find("LookupByID") == std::string::npos, "the sink does not look up a form");
			Expect(body.find("Invoke") == std::string::npos, "the sink thread does not touch Scaleform");
		}
		Expect(src.find("FaderMenu") != std::string::npos
			&& src.find("MsglogTakeMovieAllowed") != std::string::npos,
			"the reaction drain skips loading, the fader, and the main menu");
		const auto msgPoll = src.find("void PollMessages()");
		const auto msgEnd = src.find("using AdvanceFn", msgPoll);
		const auto msgBody = msgPoll != std::string::npos && msgEnd > msgPoll
			? src.substr(msgPoll, msgEnd - msgPoll) : std::string();
		Expect(msgBody.find("CommsRxPoll(now);") != std::string::npos
			&& msgBody.find("if (now - g_hudSince < 3000)") == std::string::npos,
			"the reaction drain is not gated on HUD ready");
		Expect(src.find("if (now - g_hudSince < 3000)") != std::string::npos,
			"the HUD poll still waits 3 s before F11-ready work");
		{
			const auto intro = src.find("REX::INFO(\"HUD intro start\")");
			const auto wait3 = src.find("if (now - g_hudSince < 3000)");
			Expect(intro != std::string::npos && wait3 != std::string::npos && intro < wait3, "the intro fires before the 3 s HUD-ready wait");
			Expect(src.find("REX::INFO(\"HUD intro done\")") != std::string::npos, "intro done is logged");
			Expect(src.find("REX::INFO(\"HUD intro skipped\")") != std::string::npos, "intro skipped is logged");
			Expect(src.find("REX::INFO(\"HUD intro skipped (not a save load)\")") != std::string::npos, "a loading screen that is not a save load logs the skip");
			int arms = 0;
			for (std::size_t at = 0; (at = src.find("g_splashArmed.store(true", at)) != std::string::npos; ) {
				++arms;
				at += 1;
			}
			Expect(arms == 1, "only one site arms the intro");
			const auto sink = src.find("if (loading && st == St::kBegin)");
			const auto sinkEnd = src.find("if (saving &&", sink);
			Expect(sink != std::string::npos && sinkEnd > sink, "the save-load begin branch is present");
			Expect(src.substr(sink, sinkEnd - sink).find("g_splashArmed.store(true") != std::string::npos, "a save load is what arms the intro");
			const auto loading = src.find("g_uiLoading.store(uiPub->IsMenuOpen(\"LoadingMenu\"))");
			const auto cover = src.find("if (g_coverName.load", loading);
			Expect(loading != std::string::npos && cover > loading, "the HUD loading-menu block is present");
			Expect(src.substr(loading, cover - loading).find("g_splashArmed.store(true") == std::string::npos, "the loading menu never arms the intro");
		}
		const auto proc = src.find("ProcessEvent(const RE::ShowHUDMessageEvent&");
		const auto procEnd = src.find("g_hudMsgSink", proc);
		Expect(proc != std::string::npos && procEnd != std::string::npos && procEnd > proc, "the sink method is present");
		Expect(src.substr(proc, procEnd - proc).find("Invoke") == std::string::npos, "the sink thread does not touch Scaleform");
		Expect(src.substr(proc, procEnd - proc).find("HzRxEnqueue") != std::string::npos, "the sink pushes the reaction text");
	}

	{
		// 2026-11-28: MSVC text mode strips CR, so a CRLF file looked like LF and
		// the \r\n checks failed without the file changing. Binary keeps the bytes.
		// HZF::Parse already drops a trailing CR, so the same string still parses.
		std::ifstream in("preset/HorizonUI.moragars-choice.ini", std::ios::binary);
		Expect(static_cast<bool>(in), "preset ini opens");
		std::string ini((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		Expect(ini.find("\r\n") != std::string::npos, "Moragar's Choice stays CRLF");
		Expect(ini.find("Name=Moragar's Choice") != std::string::npos, "preset name");
		Expect(ini.find("Author=Moragar") != std::string::npos, "preset author");
		Expect(ini.find("Version=0.44.3.2") != std::string::npos, "preset Version is the file version");
		Expect(ini.find("Description=The author's own settings, matching the Nexus screenshots.") != std::string::npos, "preset description");
		Expect(ini.find("NameHover=0") != std::string::npos, "Moragar's Choice sets NameHover");
		Expect(ini.find("VitalsBars=0") != std::string::npos, "Moragar's Choice sets VitalsBars");
		Expect(ini.find("StealthScale=1.15") != std::string::npos, "Moragar's Choice sets StealthScale");
		Expect(ini.find("VitalsLayout=1") != std::string::npos, "Moragar's Choice sets VitalsLayout");
		Expect(ini.find("HoverScale=0.7") != std::string::npos, "Moragar's Choice sets HoverScale");
		Expect(ini.find("TextShadow=1") != std::string::npos, "Moragar's Choice sets TextShadow");
		Expect(ini.find("StealthX=C-3") != std::string::npos && ini.find("StealthY=C127") != std::string::npos, "stealth card position");
		Expect(ini.find("MissionToastX=R172") != std::string::npos, "mission toast position");
		Expect(ini.find("ArrangeBarX=-292") != std::string::npos && ini.find("ArrangeBarY=-183") != std::string::npos, "arrange bar position");
		Expect(ini.find("HudMessagesX=R-10") != std::string::npos && ini.find("HudMessagesY=T180") != std::string::npos, "HUD messages position");
		Expect(ini.find("ScanPlanetCompact=0") != std::string::npos, "scanner planet card is not compact");
		Expect(ini.find("ScanSocialX=C-240") != std::string::npos && ini.find("ScanVitalsLayout=1") != std::string::npos, "scanner arrange keys");
		Expect(ini.find("ScopeChipX=-5") != std::string::npos && ini.find("ScopeChipY=46") != std::string::npos, "scope chip position");
		Expect(ini.find("HzRev=0") != std::string::npos, "shipped HzRev is the default counter");
		Expect(ini.find("HzRev=81") == std::string::npos && ini.find("HzRev=11") == std::string::npos, "a play session count is not shipped");
		Expect(ini.find("StartupIntro=1") != std::string::npos, "Moragar's Choice turns the welcome splash on");
		Expect(ini.find("test DLL") == std::string::npos, "preset Debug note does not call this a test DLL");
		Expect(ini.find("The comms message log is only in debug builds.") != std::string::npos, "release Debug note");
		Expect(ini.find("VehicleExitPill") == std::string::npos, "the preset does not mirror the vehicle exit default");
		Expect(ini.find("DlgPersuasionMeter") == std::string::npos, "the preset does not mirror the persuasion meter default");
		Expect(ini.find("CardBgOpacity=92") != std::string::npos, "Moragar's Choice sets CardBgOpacity");
		Expect(ini.find("SettingsOpacity=92") != std::string::npos, "Moragar's Choice sets SettingsOpacity");
		Expect(ini.find("ScanCardX=C83") != std::string::npos && ini.find("ScanCardY=C85") != std::string::npos, "Moragar's Choice sets the scanner card spot");
		Expect(ini.find("WatchX=L-40") != std::string::npos && ini.find("WatchY=B-40") != std::string::npos, "Moragar's Choice moves the watch");
		Expect(ini.find("CardShadow=12") != std::string::npos, "Moragar's Choice sets CardShadow");
		Expect(ini.find("ReactionCard=1") != std::string::npos, "Moragar's Choice sets ReactionCard");
		Expect(ini.find("ScanWorldMarkers=1") != std::string::npos, "Moragar's Choice sets ScanWorldMarkers");
		Expect(ini.find("ScopeHoldBreathChip=1") != std::string::npos && ini.find("ScopeChipScale=1") != std::string::npos, "scope chip stays on at scale 1");
		const std::string retiredA = std::string("HU") + "SD";
		const std::string retiredB = std::string("rs") + "chr";
		Expect(ini.find(retiredA) == std::string::npos && ini.find(retiredB) == std::string::npos, "no retired names in the preset");
		std::ifstream defs("Interface/HorizonUI/HorizonUI.default.ini");
		std::string def((std::istreambuf_iterator<char>(defs)), std::istreambuf_iterator<char>());
		HZF::DiffOpt o;
		o.keepUnknownKeys = false;
		o.keepUnknownSections = false;
		const auto applied = HZF::Diff(ini, def, "", o);
		Expect(applied.find("StealthX=C-3") != std::string::npos, "applying the preset writes the stealth position");
		Expect(applied.find("HudMessagesX=R-10") != std::string::npos, "applying the preset writes the HUD messages position");
		Expect(applied.find("ScanPlanetCompact=0") != std::string::npos, "applying the preset writes the planet compact flag");
		Expect(applied.find("ScopeChipX=-5") != std::string::npos, "applying the preset writes the scope chip position");
		Expect(applied.find("HzRev=") == std::string::npos, "HzRev 0 matches the default and is not copied into user.ini");
		Expect(applied.find("[Preset]") == std::string::npos, "applying a preset drops the Preset header");
	}

	{
		std::ifstream in("Interface/HorizonUI/HorizonUI.default.ini", std::ios::binary);
		Expect(static_cast<bool>(in), "default.ini opens");
		std::string ini((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		Expect(ini.find("\r\n") != std::string::npos, "default.ini stays CRLF");
		Expect(ini.find("HorizonUI.default.ini (v0.44.3.2)") != std::string::npos,
			"default.ini header is the file version");
		const auto cards = ini.find("[Cards]");
		const auto compass = ini.find("[Compass]");
		const auto veh = ini.find("VehicleExitPill=1");
		Expect(cards != std::string::npos && compass != std::string::npos && veh != std::string::npos && cards < veh && veh < compass, "VehicleExitPill defaults on under Cards");
		Expect(ini.find("; Vehicle exit prompt: 1 = Horizon pill") != std::string::npos, "VehicleExitPill has its comment");
		Expect(ini.find("F11 opens from the main HUD only (not while the scanner or a full-screen menu is open).") != std::string::npos, "the settings key comment keeps the F11 hint");
		Expect(ini.find("set in F11 > SCANNER from the main HUD (F11 does not open inside the scanner).") != std::string::npos, "the scanner comment keeps the F11 hint");
		const auto comms = ini.find("[Comms]");
		const auto scanner = ini.find("[Scanner]");
		const auto meter = ini.find("DlgPersuasionMeter=1");
		Expect(comms != std::string::npos && scanner != std::string::npos && meter != std::string::npos && comms < meter && meter < scanner, "DlgPersuasionMeter defaults on under Comms");
		Expect(ini.find("; 1 = Horizon persuasion meter (score, the highlighted reply, turns). 0 = the game's meter") != std::string::npos, "DlgPersuasionMeter has its comment");
		Expect(ini.find("ReactionCard=1") != std::string::npos, "ReactionCard defaults on");
		Expect(ini.find("VitalsLayout=0") != std::string::npos, "VitalsLayout keeps its default");
		Expect(ini.find("NameHover=0") != std::string::npos, "NameHover defaults to compact");
		Expect(ini.find("VitalsBars=0") != std::string::npos, "VitalsBars defaults to the full bars");
		Expect(ini.find("[UI]") != std::string::npos && ini.find("StartupIntro=1") != std::string::npos, "StartupIntro defaults on under UI");
		Expect(ini.find("ModuleNoteCompact=1") != std::string::npos, "the module card defaults to folded");
		Expect(ini.find("[Scope]") != std::string::npos && ini.find("ScopeHoldBreathChip=1") != std::string::npos, "the scope block is in the defaults");
		Expect(ini.find("TempUnit=0") != std::string::npos, "temperature units default to Celsius");
		Expect(ini.find("HudMessagesX=-1") != std::string::npos, "HudMessagesX defaults to the built-in column");
		Expect(ini.find("HudMessagesY=-1") != std::string::npos, "HudMessagesY defaults to the built-in column");
		Expect(ini.find("; position of the shared HUD Messages box (-1 = default)") != std::string::npos, "HudMessages comment names the box, not people");
		Expect(ini.find("companion, crew") == std::string::npos, "HudMessages comment has no person-like words");
		{
			std::ifstream hud("actionscript/horizon_block.as");
			Expect(static_cast<bool>(hud), "horizon_block.as opens");
			std::string as((std::istreambuf_iterator<char>(hud)), std::istreambuf_iterator<char>());
			const auto keysAt = as.find("HZ_LAY_KEYS:Array = [");
			const auto keysEnd = as.find("];", keysAt);
			Expect(keysAt != std::string::npos && keysEnd > keysAt, "HZ_LAY_KEYS is present");
			const auto keys = as.substr(keysAt, keysEnd - keysAt);
			std::size_t q = 0;
			int nLay = 0;
			while ((q = keys.find('"', q)) != std::string::npos) {
				const auto e = keys.find('"', q + 1);
				if (e == std::string::npos) break;
				const auto name = keys.substr(q + 1, e - q - 1);
				Expect(ini.find(name + "X=-1") != std::string::npos, (name + "X is a known Layout key").c_str());
				Expect(ini.find(name + "Y=-1") != std::string::npos, (name + "Y is a known Layout key").c_str());
				++nLay;
				q = e + 1;
			}
			Expect(nLay == 19, "every arrangeable card has Layout X/Y in the defaults (19: Active Buffs removed in 0.43.3.0 batch j)");
		}
		{
			const std::string full =
				"[Layout]\r\nHudMessagesX=0.25\r\nHudMessagesY=0.4\r\nHudMessagesZ=1\r\n"
				"MissionToastX=-1\r\n"
				"[Style]\r\nTempUnit=1\r\n"
				"[Comms]\r\nReactionCard=0\r\n";
			HZF::DiffOpt o;
			o.keepUnknownKeys = false;
			const auto saved = HZF::Diff(full, ini, "", o);
			Expect(saved.find("HudMessagesX=0.25") != std::string::npos, "HudMessagesX survives the Diff path");
			Expect(saved.find("HudMessagesY=0.4") != std::string::npos, "HudMessagesY survives the Diff path");
			Expect(saved.find("HudMessagesZ=") == std::string::npos, "an unknown Layout key is dropped");
			Expect(saved.find("TempUnit=1") != std::string::npos, "TempUnit survives the Diff path");
			Expect(saved.find("ReactionCard=0") != std::string::npos, "ReactionCard survives the Diff path");
			Expect(saved.find("MissionToastX=") == std::string::npos, "a Layout value equal to the default is not written");
			std::cout << "ok  HudMessagesX=0.25 survives Diff\n";
			std::cout << "ok  HudMessagesY=0.4 survives Diff\n";
			std::cout << "ok  HudMessagesZ is dropped\n";
			std::cout << "ok  TempUnit=1 survives Diff\n";
			std::cout << "ok  ReactionCard=0 survives Diff\n";
		}
		{
			// 0.43.3.0 batch j: the Active Buffs card is removed. Leftover keys from the 0.43.3.1 / 0.43.3.2 test builds in an
			// existing user.ini or preset must be harmless on every C++ path, against the real default.ini:
			//  load (Overlay: defaults + user.ini, the text the HUD reads), F11 save (Diff with SaveFromHud's options),
			//  preset apply (PresetToUser) and a second save (no churn). No throw, nothing else changes.
			const std::string leftUser =
				"[Style]\r\nTempUnit=1\r\n"
				"[Cards]\r\nBuffsCompact=1\r\nBuffsScale=1.2\r\nHazardScale=1.2\r\n"
				"[Layout]\r\nBuffsX=L120\r\nBuffsY=B-300\r\nHazardX=L40\r\n"
				"[Rules]\r\nBuffsRule=2\r\n"
				"[ActiveBuffs]\r\n; Active Buffs card\r\nActiveBuffs=0\r\nBuffsMax=9\r\nBuffsShow=1\r\nBuffsRule=2\r\n";
			Expect(ini.find("Buffs") == std::string::npos && ini.find("[ActiveBuffs]") == std::string::npos, "leftovers: default.ini has no Active Buffs key or section");
			// load: the merged text keeps every real value; the leftovers ride along as keys no HUD setting reads
			const auto merged = HZF::Overlay(ini, leftUser);
			Expect(merged.find("TempUnit=1") != std::string::npos && merged.find("HazardScale=1.2") != std::string::npos && merged.find("HazardX=L40") != std::string::npos, "leftovers: load keeps TempUnit / HazardScale / HazardX");
			Expect(merged.find("ShowAfflictions=1") != std::string::npos && merged.find("HazardStatus=1") != std::string::npos, "leftovers: load keeps the Afflictions / Hazard defaults");
			Expect(merged.size() > ini.size(), "leftovers: load does not lose default.ini text");
			// F11 save: the HUD's full text has no Buffs key (its writer no longer writes one); user.ini still has them
			const std::string full = "[Style]\r\nTempUnit=1\r\n[Cards]\r\nHazardScale=1.2\r\n[Layout]\r\nHazardX=L40\r\n";
			HZF::DiffOpt o;   // SaveFromHud: the defaults (keepUnknownKeys false, keepUnknownSections true)
			const auto saved = HZF::Diff(full, ini, leftUser, o);
			Expect(saved.find("BuffsX=") == std::string::npos && saved.find("BuffsY=") == std::string::npos, "leftovers: save drops [Layout] BuffsX / BuffsY (unknown key of a known section)");
			Expect(saved.find("BuffsCompact=") == std::string::npos && saved.find("BuffsScale=") == std::string::npos, "leftovers: save drops [Cards] BuffsCompact / BuffsScale");
			const auto abAt = saved.find("[ActiveBuffs]");
			const auto ruleAt = saved.find("BuffsRule=");
			Expect(ruleAt != std::string::npos && abAt != std::string::npos && ruleAt > abAt && saved.find("BuffsRule=", ruleAt + 1) == std::string::npos, "leftovers: save drops [Rules] BuffsRule (the one left is inside the inert [ActiveBuffs] copy)");
			Expect(abAt != std::string::npos && saved.find("BuffsMax=9", abAt) != std::string::npos && saved.find("ActiveBuffs=0", abAt) != std::string::npos, "leftovers: an [ActiveBuffs] section is kept verbatim as an unknown section (inert: the HUD reads none of its keys)");
			Expect(saved.find("TempUnit=1") != std::string::npos && saved.find("HazardScale=1.2") != std::string::npos && saved.find("HazardX=L40") != std::string::npos, "leftovers: save keeps TempUnit / HazardScale / HazardX");
			// a second save of the result changes nothing (no churn, so nothing for an update backup to differ on)
			const auto saved2 = HZF::Diff(full, ini, saved, o);
			Expect(saved2 == saved, "leftovers: a second save is byte-identical");
			// preset apply: a preset holding the leftovers, over a user.ini holding them
			const auto applied = HZF::PresetToUser("[Preset]\r\nName=Old\r\n" + leftUser, ini, leftUser);
			Expect(applied.find("Buffs") == std::string::npos && applied.find("[ActiveBuffs]") == std::string::npos, "leftovers: a preset apply writes no Active Buffs key or section");
			Expect(applied.find("TempUnit=1") != std::string::npos && applied.find("HazardScale=1.2") != std::string::npos && applied.find("HazardX=L40") != std::string::npos, "leftovers: a preset apply keeps the preset's real values");
			const auto other = HZF::PresetToUser("[Preset]\r\nName=Other\r\n[Style]\r\nTempUnit=1\r\n", ini, saved);
			Expect(other.find("Buffs") == std::string::npos && other.find("TempUnit=1") != std::string::npos, "leftovers: a preset without them over a user.ini with them leaves no Active Buffs key");
			std::cout << "ok  leftover Active Buffs keys: load, save, second save and preset apply checked\n";
		}
	}

	{
		std::vector<std::string> hidden;
		HZF::HidePresetId(hidden, "u:my_look.ini");
		HZF::HidePresetId(hidden, "u:my_look.ini");
		Expect(HZF::PresetIdHidden(hidden, "u:my_look.ini"), "hiding a saved preset id records it");
		Expect(HZF::PresetIdHidden(hidden, "U:MY_LOOK.INI"), "hidden ids compare case-insensitively");
		ExpectEq(HZF::JoinPresetIds(hidden), "u:my_look.ini", "a second hide does not duplicate the id");
		Expect(HZF::SplitPresetIds("u:a.ini, u:b.ini").size() == 2, "state.ini csv splits hidden ids");
		HZF::UnhidePresetId(hidden, "u:my_look.ini");
		Expect(!HZF::PresetIdHidden(hidden, "u:my_look.ini"), "saving the same name shows the preset again");
		Expect(!HZF::PresetIdHidden({}, "u:missing.ini"), "an empty hidden list shows every preset");
	}

	{
		const std::vector<std::string> ids = {
			"u:comma,name.ini",
			"u:semi;name.ini",
			"u:both,;x.ini",
			"u:plain.ini"
		};
		const auto lines = HZF::FormatHiddenPresetLines(ids);
		Expect(lines.find("Hidden0=") != std::string::npos, "hidden ids use one key each");
		Expect(lines.find("HiddenPresets=") == std::string::npos, "hidden ids are not a csv list");
		Expect(lines.find(';') == std::string::npos || lines.find("%3B") != std::string::npos,
			"a semicolon in an id is encoded");
		auto doc = HZF::Parse(std::string("[State]\r\n") + lines);
		auto* st = doc.Find("state");
		Expect(st != nullptr, "hidden lines parse as [State]");
		std::vector<std::string> got;
		if (st) HZF::CollectHiddenPresetIds(st->kv, got);
		Expect(got.size() == ids.size(), "HiddenN round-trips every id");
		for (const auto& id : ids)
			Expect(HZF::PresetIdHidden(got, id), ("round-trip keeps " + id).c_str());

		std::vector<std::string> many;
		many.reserve(80);
		for (int i = 0; i < 80; ++i)
			many.push_back("u:preset_" + std::to_string(i) + "_longish_saved_name.ini");
		const auto manyLines = HZF::FormatHiddenPresetLines(many);
		Expect(manyLines.size() > 800, "hidden ids are not capped at 800 characters");
		auto manyDoc = HZF::Parse(std::string("[State]\r\n") + manyLines);
		std::vector<std::string> manyGot;
		if (auto* ms = manyDoc.Find("state"))
			HZF::CollectHiddenPresetIds(ms->kv, manyGot);
		Expect(manyGot.size() == many.size(), "a long hidden list round-trips");

		auto legacy = HZF::SplitPresetIds("u:a.ini,u:b.ini");
		Expect(legacy.size() == 2, "legacy HiddenPresets= csv still splits");

		auto mixed = HZF::Parse(
			"[State]\r\nHidden0=u:new.ini\r\nHiddenPresets=u:old.ini,u:new.ini\r\n");
		std::vector<std::string> mixedGot;
		if (auto* ms = mixed.Find("state"))
			HZF::MergeHiddenPresetState(ms->kv, mixedGot);
		Expect(HZF::PresetIdHidden(mixedGot, "u:new.ini"), "HiddenN ids are kept");
		Expect(HZF::PresetIdHidden(mixedGot, "u:old.ini"), "legacy HiddenPresets ids are unioned");
		Expect(mixedGot.size() == 2, "union does not duplicate the shared id");

		std::vector<std::string> many2k;
		many2k.reserve(2000);
		for (int i = 0; i < 2000; ++i)
			many2k.push_back("u:preset_" + std::to_string(i) + ".ini");
		const auto lines2k = HZF::FormatHiddenPresetLines(many2k);
		auto doc2k = HZF::Parse(std::string("[State]\r\n") + lines2k);
		std::vector<std::string> got2k;
		const auto t0 = std::chrono::steady_clock::now();
		if (auto* s2 = doc2k.Find("state"))
			HZF::CollectHiddenPresetIds(s2->kv, got2k);
		const auto ms2k = std::chrono::duration<double, std::milli>(
			std::chrono::steady_clock::now() - t0).count();
		Expect(got2k.size() == many2k.size(), "2000 hidden ids collect");
		Expect(ms2k < 50.0, "2000-id collect runs in well under 50 ms");
	}

	{
		std::ifstream in("xmake.lua");
		Expect(static_cast<bool>(in), "xmake.lua opens");
		std::string lua((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		Expect(lua.find("set_version(\"0.44.3.2\")") != std::string::npos, "xmake version is the 4-part file version");
		Expect(lua.find("set_version(\"0.42.0\")") == std::string::npos, "xmake version is not the 3-part schema");
		std::ifstream cpp("res/horizonui-plugin.cpp.in");
		Expect(static_cast<bool>(cpp), "plugin version template opens");
		std::string plugin((std::istreambuf_iterator<char>(cpp)), std::istreambuf_iterator<char>());
		Expect(plugin.find("v.PluginVersion({ ${COMMONLIB_PLUGIN_VERSION_MAJOR}, ${COMMONLIB_PLUGIN_VERSION_MINOR}, ${COMMONLIB_PLUGIN_VERSION_PATCH}, ${HZ_FILE_VERSION_BUILD} });") != std::string::npos, "SFSE plugin version uses the file-version build");
	}

	// r6 item 2: [Scanner] HideWatchWhileScanning (default 0) goes through the C++ preset / user.ini path like the other
	// scanner keys: a known default.ini key, so Diff keeps it when it differs and drops it when it is the default.
	{
		std::ifstream in("Interface/HorizonUI/HorizonUI.default.ini", std::ios::binary);
		std::string def((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		const auto sc = def.find("[Scanner]");
		const auto hw = def.find("\r\nHideWatchWhileScanning=0\r\n");
		const auto nx = def.find("\r\n[", sc + 1);
		Expect(sc != std::string::npos && hw != std::string::npos && hw > sc && hw < nx, "r6: default.ini has HideWatchWhileScanning=0 under [Scanner]");
		const std::string on = "[Scanner]\r\nHideWatchWhileScanning=1\r\n";
		const std::string full = HZF::Overlay(def, on);
		HZF::DiffOpt o;   // SaveFromHud's options
		const auto saved = HZF::Diff(full, def, "", o);
		Expect(saved.find("[Scanner]") != std::string::npos && saved.find("HideWatchWhileScanning=1") != std::string::npos, "r6: F11 save writes HideWatchWhileScanning=1 to user.ini");
		const auto savedOff = HZF::Diff(def, def, "", o);
		Expect(savedOff.find("HideWatchWhileScanning") == std::string::npos, "r6: the default (0) is not written");
		// main.cpp PresetDiff / PresetToUser: Diff of the text without [Preset], unknown keys and sections dropped
		HZF::DiffOpt po;
		po.keepUnknownKeys = false;
		po.keepUnknownSections = false;
		const auto body = HZF::Diff(HZF::StripSection(full, "preset"), def, "", po);
		Expect(body.find("HideWatchWhileScanning=1") != std::string::npos, "r6: a saved preset holds HideWatchWhileScanning=1");
		const std::string preset = "[Preset]\r\nName=Watch\r\nAuthor=Player\r\nVersion=0.42.0\r\n\r\n" + on;
		const auto applied = HZF::Diff(HZF::StripSection(preset, "preset"), def, "", po);
		Expect(applied.find("HideWatchWhileScanning=1") != std::string::npos, "r6: applying that preset sets HideWatchWhileScanning=1");
		const auto back = HZF::Diff(HZF::StripSection("[Preset]\r\nName=Plain\r\n\r\n[Scanner]\r\nScanUnits=1\r\n", "preset"), def, "", po);
		Expect(back.find("HideWatchWhileScanning") == std::string::npos, "r6: a preset without the key puts it back to the default (rule 2)");
		HZF::Doc d = HZF::Parse(HZF::Overlay(def, applied));
		auto s2 = d.Find("scanner");
		Expect(s2 && s2->kv.count("hidewatchwhilescanning") && s2->kv["hidewatchwhilescanning"].second == "1", "r6: the merged text the HUD reads has HideWatchWhileScanning=1");
	}

	// r6 item 4: the watch logger wrote nothing. [Debug] WatchLog has no default-INI key on purpose, and the F11 save
	// (SaveFromHud: Diff with keepUnknownKeys=false) dropped every [Debug] key that is not in default.ini, so the first
	// save after WatchLog=1 was typed in removed it and LoadIni read WatchLog=0. This block fails on 442931a.
	{
		std::ifstream in("Interface/HorizonUI/HorizonUI.default.ini", std::ios::binary);
		std::string def((std::istreambuf_iterator<char>(in)), std::istreambuf_iterator<char>());
		Expect(def.find("WatchLog") == std::string::npos, "r6: default.ini still has no WatchLog key (private diag)");
		// the tester's [Debug] block (ba84a797 INI, CRLF, WatchLog=1 last)
		const std::string user = "[Cards Extra]\r\nWatchStyle=0\r\n\r\n[Debug]\r\nDebug=0\r\nPerfDiag=1\r\nPerfMode=0\r\nPerfDump=1\r\nPerfScan=1\r\nPerfDumpWait=20\r\nPerfSettleMs=2000\r\nWatchLog=1\r\n";
		auto readKey = [](const std::string& a_merged, const char* a_k) {   // LoadIni's reader: any section, last one wins
			HZF::Doc d = HZF::Parse(a_merged);
			std::string v;
			for (auto& sec : d.secs)
				if (auto it = sec.kv.find(a_k); it != sec.kv.end()) v = it->second.second;
			return v;
		};
		Expect(readKey(HZF::Overlay(def, user), "watchlog") == "1" && readKey(HZF::Overlay(def, user), "perfdiag") == "1", "r6: LoadIni reads WatchLog=1 and PerfDiag=1 from that user.ini");
		// F11 save: the HUD's full text does not carry WatchLog (it is not a setting)
		const std::string full = HZF::Overlay(def, "[Debug]\r\nPerfDiag=1\r\nPerfDump=1\r\nPerfDumpWait=20\r\n");
		HZF::DiffOpt so;   // SaveFromHud's options
		const auto saved = HZF::Diff(full, def, user, so);
		Expect(saved.find("WatchLog=1") != std::string::npos, "r6: F11 save keeps the player's [Debug] WatchLog=1 (dropped before r6)");
		Expect(readKey(HZF::Overlay(def, saved), "watchlog") == "1", "r6: after the save LoadIni still reads WatchLog=1");
		const auto saved2 = HZF::Diff(HZF::Overlay(def, saved), def, saved, so);
		Expect(saved2.find("WatchLog=1") != std::string::npos, "r6: a second save keeps it too");
		Expect(HZF::Diff(full, def, "[Cards]\r\nNoSuchKey=1\r\n", so).find("NoSuchKey") == std::string::npos, "r6: an unknown key of another known section is still dropped");
		Expect(HZF::Diff(full, def, "", so).find("WatchLog") == std::string::npos, "r6: WatchLog is never added when the player did not write it");
		// preset apply: r7 (S-4) calls the real HZF::PresetToUser (hz_preset_apply.h, used by main.cpp). The preset's [Debug]
		// is skipped, the player's own [Debug] stays, WatchLog included.
		const std::string preset = "[Preset]\r\nName=X\r\n\r\n[Scanner]\r\nScanUnits=1\r\n\r\n[Debug]\r\nWatchLog=0\r\nPerfDiag=0\r\n";
		const auto applied = HZF::PresetToUser(preset, def, user);
		Expect(applied.find("WatchLog=1") != std::string::npos && applied.find("PerfDiag=1") != std::string::npos, "r6: applying a preset keeps the player's WatchLog=1");
		Expect(applied.find("WatchLog=0") == std::string::npos && applied.find("PerfDiag=0") == std::string::npos && applied.find("[Preset]") == std::string::npos, "r7 S-4: the preset's own [Debug] and [Preset] never reach user.ini");
		Expect(applied.find("ScanUnits=1") != std::string::npos, "r7 S-4: the preset's settings are applied");
		Expect(readKey(HZF::Overlay(def, applied), "watchlog") == "1", "r7 S-4: LoadIni reads WatchLog=1 after a preset apply");
		const auto fresh = HZF::PresetToUser(preset, def);
		Expect(fresh.find("WatchLog") == std::string::npos, "r7 S-4: a preset applied with no old user.ini adds no WatchLog (diagnostics stay off)");
		const auto keepHk = HZF::PresetToUser(preset, def, "[Hotkeys]\r\nSettingsKey=F10\r\n");
		Expect(keepHk.find("SettingsKey=F10") != std::string::npos, "r7 S-4: the player's personal keys ([Hotkeys]) stay, as before the move");
		{
			// 0.43.5: the scanner game-setting choices are personal. A preset Apply used to put ScanHighlightArea back to
			// Vanilla (seen on a real PC: MAX before the Apply, VANILLA after).
			const std::string oldU = "[Scanner]\r\nScanHighlightArea=4\r\nScanOutlineThickness=2\r\nScanReach=1\r\nScanUnits=1\r\n";
			const auto keepScan = HZF::PresetToUser("[Preset]\r\nName=P\r\n[Scanner]\r\nScanMaxSignals=3\r\n", def, oldU);
			const auto lay = HZF::Overlay(def, keepScan);
			Expect(readKey(lay, "scanhighlightarea") == "4" && readKey(lay, "scanoutlinethickness") == "2" && readKey(lay, "scanreach") == "1", "0.43.5: a preset Apply keeps the player's own HIGHLIGHT AREA, OUTLINE THICKNESS and SCAN REACH");
			Expect(readKey(lay, "scanmaxsignals") == "3" && readKey(lay, "scanunits") == "0", "0.43.5: the preset's other [Scanner] keys still apply and unlisted ones go back to the defaults");
			const auto withScan = HZF::PresetToUser("[Preset]\r\nName=P\r\n[Scanner]\r\nScanHighlightArea=2\r\nScanReach=3\r\n", def, "");
			Expect(readKey(HZF::Overlay(def, withScan), "scanhighlightarea") == "1" && readKey(HZF::Overlay(def, withScan), "scanreach") == "0", "0.43.5: a preset never sets them (an old preset that lists them changes nothing)");
			Expect(HZF::StripPersonal("[Scanner]\r\nScanHighlightArea=2\r\nScanReach=3\r\nScanUnits=1\r\n").find("ScanHighlightArea") == std::string::npos && HZF::StripPersonal("[Scanner]\r\nScanReach=3\r\nScanUnits=1\r\n").find("ScanUnits=1") != std::string::npos, "0.43.5: a saved preset leaves them out and keeps the other [Scanner] keys");
		}
		Expect(HZF::OnlySection(user, "debug").find("[Debug]") == 0 && HZF::OnlySection(user, "cards").empty(), "r6: OnlySection returns one section, or nothing");
		std::ifstream mc("src/main.cpp");
		std::string m((std::istreambuf_iterator<char>(mc)), std::istreambuf_iterator<char>());
		std::ifstream ph("src/hz_preset_apply.h");
		std::string pa((std::istreambuf_iterator<char>(ph)), std::istreambuf_iterator<char>());
		Expect(pa.find("return Diff(p, a_defs, OnlySection(a_oldUser, \"debug\"), o);") != std::string::npos, "r6: PresetToUser passes the old [Debug] to Diff (r7: in hz_preset_apply.h)");
		Expect(m.find("inline std::string PresetToUser(") == std::string::npos && m.find("\n#include \"hz_preset_apply.h\"") != std::string::npos
			&& m.find("PresetToUser(pr, defs)") != std::string::npos && m.find("PresetToUser(text, defs, old)") != std::string::npos, "r7 S-4: main.cpp includes hz_preset_apply.h and calls that one PresetToUser (no second copy)");
		{
			const auto inc = m.find("\n#include \"hz_preset_apply.h\"");
			const auto lastNs = m.rfind("namespace HZ", inc);
			const auto lastClose = m.rfind("\n}", inc);
			Expect(inc != std::string::npos && lastClose > lastNs && m.find("\n#include \"hz_ini_diff.h\"") < inc, "r7 S-4: hz_preset_apply.h is included at file scope, after hz_ini_diff.h");
		}
		Expect(m.find("Diff(a_full, Defaults(a_p), user, o)") != std::string::npos, "r6: main.cpp SaveFromHud passes the old user.ini to Diff");
		Expect(m.find("if (get(\"watchlog\", v)) g_wlOn.store(hzperf::Parse01(v), std::memory_order_relaxed);") != std::string::npos
			&& m.find("REX::INFO(\"watchlog: {} ([Debug] WatchLog={}, needs PerfDiag=1)\"") != std::string::npos, "r6: LoadIni reads [Debug] WatchLog and logs its state once per read when PerfDiag=1");
	}

	if (g_fails) {
		std::cerr << g_fails << " failed\n";
		return 1;
	}
	std::cout << "preset list tests passed\n";
	return 0;
}
