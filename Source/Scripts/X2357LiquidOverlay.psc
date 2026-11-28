ScriptName X2357LiquidOverlay Extends Quest
{Private liquid overlay for AISS scenes. Mesh carrier: equips one or two ARMO shells on adult human scene participants at
the finish and removes them afterwards. The trigger, scene detection, adult gate and picker are the proven first build.
Lifecycle is written out below because working rule 11 says it comes first. Trigger is verified in game (2026-11-04,
three fires logged). Items drew in game on 2026-11-05 (diagnostic build, cap, limbs, face and lower marks). Marks use the alpha test
material that drew there.}

; ==================================================================================================
; LIFECYCLE
; START   Start Game Enabled quest X2357LO_Quest (0x800). OnQuestInit -> Arm(). Every load ->
;         Actor.OnPlayerLoadGame -> Arm() again, because the OSF callback token does not survive a load.
; TRIGGER OSF callback with EVENT_NODE_ENTER and EVENT_SCENE_END for all scenes. No scene file is edited.
;         NODE_ENTER: first clear any overlay a participant still wears from an earlier scene.
;           clip in an adult folder (see AdultClip) -> scene becomes ARMED.
;           ARMED and clip is a finish clip (private packs, file name f_*) -> FIRE, placement from the clip name.
;         STAGE HIT: GE and Snu Snu have no finish clip, and OSF gives no stage count, so the last stage cannot be
;           told from the others. Each stage of an armed scene outside the private packs lands one hit StageHitSeconds
;           after it starts. AISS stops such a scene one interval (25 s) after the last stage starts, so the last hit
;           lands about 12 s before the stop, the same margin a private finish clip has. A transition stage is too
;           short to reach it. The zone comes from the clip name (ZoneForPack).
;         SCENE_END: ARMED and nothing fired yet (a private scene cut off before its finish, or a stage shorter than
;           StageHitSeconds) -> FIRE with FACE looks only, because OSF/AISS redress at scene end
;           and a body shell would be under clothes.
;         A scene that was never ARMED never fires. Hugs, dances, gestures and kisses stay silent.
; OWNER   This script owns every overlay item. One ledger row per worn item: actor, item, expiry, scene handle.
;         TryEquip puts an item on; its retry CheckWorn repeats that for a row already claimed; both pass the
;         adult gate first. Teardown is the only place a row comes off; ClearActor sweeps items with no row.
;         Assignment only: AddItem + EquipItem on a slot few outfits use (slots 14, 12, 60, 61, 56 and 53), undone by UnequipItem + RemoveItem.
;         No faction, base record, actor value, outfit or face data is touched.
; EXITS   Every exit below reaches Teardown or ClearActor.
;         Timer: expiry passes (MaxSeconds after the fire, or EndDelaySeconds after the scene ends).
;         Scene end, stop, abort, player left: all deliver SCENE_END, which shortens expiry to EndDelaySeconds.
;         New scene on the same actor: an adult scene adopts that actor's rows, so marks carry over into it.
;           Any other scene (hug, kiss, gesture) clears them at NODE_ENTER.
;         Ledger full: the row closest to expiry is torn down before its slot is reused. Never overwritten.
;         Later hit on one actor: never clears the actor. It fills a free slot; only when both slots of a
;           region are taken does it tear down one row there, a light one first, and put the new look in its place.
;         Pending hits: SceneHits is zeroed at SCENE_END, on reload and by every sweep, so none fires after a scene.
;         Reload (any time): Arm() tears down every row and sweeps every actor in Touched, so a save made
;           during an overlay never keeps one.
;         Actor unloaded or dead: RemoveItem works on an inventory, and the row still expires (INFERRED).
;         Quest stop: OnQuestShutdown sweeps. Console: StopAll sweeps.
;         Uninstall: the items are mod forms; the engine drops missing forms from inventories.
; REDRESS OSF strips through its own ledger and restores only what it hid. AISS snapshots worn forms before a
;         scene and equips exactly those afterwards. Neither strips at scene end, so neither removes a shell early.
;         The one way to leave one behind: a NEW scene starts while a shell is still worn, AISS records it in
;         that scene's snapshot, and its redress equips it again, which also adds it back to the inventory.
;         So every SCENE_END arms a sweep: for SweepSeconds each tick removes overlay items from every actor in
;         Touched that holds one with no ledger row. One FormList call per actor, as vanilla does
;         (QF_OE_KT_KeepInMine GetItemCount and RemoveItem on a FormList). An actor who still has rows is checked
;         too, by item: a swapped-out shell can come back through the redress while the others are still live.
;         SweepSeconds outlasts EndDelaySeconds for that reason.
;         If anything unequips a shell during a scene (a new scene's strip), the tick equips it again, at most
;         MaxRetries times per row. After SCENE_END it does not: the redress owns the slots then, so if a garment
;         takes a shell's slot the garment stays on and the row just waits for its expiry. A new adult scene that
;         adopts the row gives it its retries back.
; KEEP    With the AISS keep-worn registry (see KeepRegister) a shell that is worn when a new scene starts is not stripped by AISS and is
;         not in AISS's redress list, so the retry above is only the fallback. OSF's own strip is separate: an item OSF should leave on needs
;         an entry in the .osfgear.json this mod ships (OSF\x2357liquidoverlay.osfgear.json).
; GUARDS  2026-11-06, after the owner's PC froze when he selected the marks in a Manage menu (the cause is not proven). The items carry the Non-Playable flag, so inventory
;         menus do not list them, and the tick does nothing while the game is menu-paused, so no item goes on or off while a menu is drawing that actor.
; STATE   SceneHandles/SceneStates: 8 slots, ring. Ledger arrays: 24 rows. Touched: 16 actors, ring.
;         SceneHits/SceneZones/SceneDue: 8. ItemUsed: 22. LedgerCode: 24. All script variables, all persist, all bounded.
; ADULT GATE, in one place: TryEquip -> ActorIsAdultHuman, before every AddItem. The retry in the tick goes
;         through the same function.
;         IsChild() false AND GetRace() == HumanRace 0000347D, fetched by name from Starfield.esm.
;         Allow-list: None race, unknown race, modded race, failed lookup -> refused.
;         The ARMA lists HumanRace only, so a shell cannot render on any other race even if equipped.
;         Scene path adds: the actor is on OSF's participant roster of a scene whose clips are adult-only.
;         The Test* console functions have no scene, so they rest on the actor test alone.
; TARGETS Female participants that pass the gate (cap 4). If none, the last participant that passes
;         (second role, male pair). Sex read from GetLeveledActorBase, as AISS's role binding does.
; VARIATION look = placement number 0..10 (face1-5, chest1-3, lower1-3). strength = light/heavy, 22 items.
;         CYCLE: ItemUsed is a bag over those 22. A draw takes a random unused item the zone allows, and the zone's
;         items come back only once all of them have been used, so every variation shows before any repeats.
;         STACK: each region has two layers, each its own biped slot: face 60 then 14, chest 61 then 12,
;         lower 56 then 53. Layer 2 is a second ARMO set (ArmoLayer2) on the same meshes. Slots are the README table.
;         A shell must share neither the ARMO nor the ARMA slot of a worn garment: the ARMO slot decides which one the engine unequips (the redress put the
;         boots on slot 15 back and pushed a face look off), the ARMA slot decides which one is drawn (Amara's jeans draw in 13, so a lower look on 13 made them
;         vanish while still counted worn). So the shells use the least claimed bits, and the first layer of face and chest (the one seen over clothes) takes the cleanest, 60 and 61: in a group scene Sophia Grace's outfit hid her face mark on 14, which about 215 modded outfit addons draw in.
;         A finish lands HitsFor hits, PulseSeconds apart: men in the scene, plus 0 or 1, so a gangbang stacks far
;         more than a couple. The first hit follows the clip (ZoneForClip); forced for f_breast and f_kneel,
;         preferred on PreferPercent of draws otherwise. Later hits go to an empty region, then a second layer,
;         then swap a look in a full region, which is how a long finish keeps changing. f_breast stays on the
;         chest and the scene-end path on the face. Marks carry across adult scenes while their rows are live.
; FAILS   Every refusal traces why, behind TraceOn: [X2357LO] lines in Papyrus.0.log. Each equip logs the
;         IsEquipped reading one tick later, so "script ran, item not worn" and "worn, not drawn" are separate.
; ACCEPT  See README.md in the mod folder.
; ==================================================================================================

Int Property LookCount = 11 AutoReadOnly
Int Property SlotCount = 8 AutoReadOnly
Int Property LedgerCount = 24 AutoReadOnly
Int Property TouchedCount = 16 AutoReadOnly
Int Property MaxTargets = 4 AutoReadOnly     ; women marked per scene. 4 women x 6 marks (2 layers x 3 regions) = 24 rows, exactly LedgerCount. Raised from 3 on 2026-11-06 for 5-actor scenes; more would need a bigger ledger, which an existing save would not grow
Int Property MaxRetries = 3 AutoReadOnly
Int Property ArmoBase = 0x880 AutoReadOnly
Int Property TestBase = 0x8A0 AutoReadOnly
Int Property ArmoLayer2 = 0x8D0 AutoReadOnly
Int Property ItemCount = 22 AutoReadOnly
Int Property MaxHits = 5 AutoReadOnly
Int Property PulseTimer = 2 AutoReadOnly
Int Property StageTimer = 3 AutoReadOnly
Float Property StageHitSeconds = 13.0 AutoReadOnly
Float Property PulseSeconds = 3.5 AutoReadOnly
; How long an overlay lasts. A row expires MaxSeconds after the fire, or EndDelaySeconds after its scene ends if that is sooner, and a finish fires at the end of the scene,
; so EndDelaySeconds is what the player sees. Both were 60 and 180 until 2026-11-05, when the owner asked for longer. MaxSeconds is a property because a variable keeps its
; old value in a save, so changing its number would not have reached an existing one. SweepSeconds must stay above EndDelaySeconds, by 25 s as it was.
Float Property EndDelaySeconds = 300.0 AutoReadOnly
Float Property MaxSeconds = 900.0 AutoReadOnly     ; the hard cap, 15 minutes, counted from the latest hit on the actor: every new hit starts it again for the whole stack (RefreshRows)
Int Property ItemListId = 0x801 AutoReadOnly
Int Property QuestId = 0x800 AutoReadOnly
Int Property AissQuestId = 0x810 AutoReadOnly    ; the quest of x2357aiss.esm that holds the keep-worn registry, see KeepRegister
Int Property TickTimer = 1 AutoReadOnly
Float Property TickSeconds = 5.0 AutoReadOnly
Float Property SweepSeconds = 325.0 AutoReadOnly
; Zone codes returned by ZoneForClip
Int Property ZoneAny = 0 AutoReadOnly
Int Property ZoneFace = 1 AutoReadOnly
Int Property ZoneChest = 2 AutoReadOnly
Int Property ZoneBack = 3 AutoReadOnly
Int Property ZoneFront = 4 AutoReadOnly
Int Property ZoneForced = 10 AutoReadOnly
; True forces heavy strength and a second look on every fire, so one scene shows the most. A property, not a
; variable, because a variable's old value is kept in the save. False for normal play.
Bool Property DiagnosticBuild = False AutoReadOnly

Bool TraceOn = True
Int PreferPercent = 85
Int Token = 0
Int[] SceneHandles
Int[] SceneStates          ; 0 free, 1 armed, 2 fired
Int SceneNext = 0
Actor[] LedgerActors
Form[] LedgerItems
Float[] LedgerExpiry
Int[] LedgerScene
Int[] LedgerRetries
Actor[] Touched
Int TouchedNext = 0
Float SweepUntil = 0.0
Float EndDelayChosen = 0.0     ; seconds, set by the console command SetMinutes; 0 means EndDelaySeconds
Bool TickRunning = False
Int[] LedgerCode           ; item 0..21, plus 22 on layer 2; -1 for a console test row
Int[] SceneHits            ; hits still to land on a scene's finish
Int[] SceneZones
Int[] ItemUsed             ; the cycle bag
Float[] SceneDue           ; real time of the next stage hit, 0 for none

String Function Plugin() Global
  Return "x2357liquidoverlay.esm"
EndFunction

Function Log(String s)
  If TraceOn
    Debug.Trace("[X2357LO] " + s)
  EndIf
EndFunction

; ---- lifecycle ----------------------------------------------------------------------------------

Event OnQuestInit()
  Self.Arm()
EndEvent

Event Actor.OnPlayerLoadGame(Actor akSender)
  Self.Arm()
EndEvent

Event OnQuestShutdown()
  Self.SweepAll()
EndEvent

; Each array has its own guard: a save from the first build already holds SceneHandles but none of the rest.
Function MakeArrays()
  If !SceneHandles
    SceneHandles = new Int[8]
    SceneStates = new Int[8]
  EndIf
  If !LedgerActors
    LedgerActors = new Actor[24]
    LedgerItems = new Form[24]
    LedgerExpiry = new Float[24]
    LedgerScene = new Int[24]
    LedgerRetries = new Int[24]
  EndIf
  If !Touched
    Touched = new Actor[16]
  EndIf
  If !LedgerCode
    LedgerCode = new Int[24]
    Int i = 0
    While i < 24
      LedgerCode[i] = -1
      i += 1
    EndWhile
  EndIf
  If !SceneHits
    SceneHits = new Int[8]
    SceneZones = new Int[8]
  EndIf
  If !ItemUsed
    ItemUsed = new Int[22]
  EndIf
  If !SceneDue
    SceneDue = new Float[8]
  EndIf
EndFunction

Function Arm()
  Self.MakeArrays()
  ; a load invalidates scene handles
  Int k = 0
  While k < SlotCount
    SceneHandles[k] = 0
    SceneStates[k] = 0
    SceneHits[k] = 0
    SceneDue[k] = 0.0
    k += 1
  EndWhile
  ; a timer may or may not come back with the save, so the tick state is reset, never trusted
  Self.CancelTimer(TickTimer)
  Self.CancelTimer(PulseTimer)
  Self.CancelTimer(StageTimer)
  TickRunning = False
  SweepUntil = 0.0
  Self.SweepAll()
  Self.ArmSweep()
  Actor playerRef = Game.GetPlayer()
  Self.UnregisterForRemoteEvent(playerRef, "OnPlayerLoadGame")
  Self.RegisterForRemoteEvent(playerRef, "OnPlayerLoadGame")
  If !OSF.IsReady()
    Self.Log("OSF not ready, no callback registered")
    Token = 0
    Return
  EndIf
  If Token != 0
    OSF.UnregisterSceneCallback(Token)
  EndIf
  Token = OSF.RegisterSceneCallback(Self as ScriptObject, "OnSceneEvent", 0, OSF.EVENT_NODE_ENTER() + OSF.EVENT_SCENE_END())
  Self.Log("armed, callback token " + Token + ", mesh carrier, diagnostic " + DiagnosticBuild)
EndFunction

; ---- scene slots --------------------------------------------------------------------------------

Int Function SlotFor(Int aiHandle, Bool abCreate)
  Int i = SceneHandles.Find(aiHandle)
  If i >= 0 || !abCreate
    Return i
  EndIf
  i = SceneNext
  SceneNext = (SceneNext + 1) % SlotCount
  SceneHandles[i] = aiHandle
  SceneStates[i] = 0
  SceneHits[i] = 0
  SceneDue[i] = 0.0
  Return i
EndFunction

Function OnSceneEvent(OSFTypes:SceneEvent akEvent)
  If !akEvent || akEvent.sceneHandle <= 0
    Return
  EndIf
  Int handle = akEvent.sceneHandle
  If akEvent.eventType == OSF.EVENT_NODE_ENTER()
    Self.OnNodeEnter(handle)
  ElseIf akEvent.eventType == OSF.EVENT_SCENE_END()
    Self.OnSceneEnd(handle)
  EndIf
EndFunction

Function OnNodeEnter(Int aiHandle)
  Actor[] who = OSF.GetSceneParticipants(aiHandle)
  If !who || who.Length == 0
    Return
  EndIf
  String clip = OSF.GetCurrentAnimation(who[0])
  If clip == ""
    ; the clip may not be set yet when the event is delivered
    Utility.Wait(0.3)
    clip = OSF.GetCurrentAnimation(who[0])
  EndIf
  Self.Log("scene " + aiHandle + " node clip '" + clip + "'")
  If !X2357LiquidOverlay.AdultClip(clip)
    Self.ClearOlderScenes(who, aiHandle)
    Int known = Self.SlotFor(aiHandle, False)
    If known >= 0
      SceneDue[known] = 0.0
    EndIf
    Return
  EndIf
  Self.AdoptRows(who, aiHandle)
  Int slot = Self.SlotFor(aiHandle, True)
  If SceneStates[slot] == 0
    SceneStates[slot] = 1
    Self.Log("scene " + aiHandle + " armed")
  EndIf
  If SceneStates[slot] == 1 && X2357LiquidOverlay.FinishClip(clip)
    SceneStates[slot] = 2
    Int zone = X2357LiquidOverlay.ZoneForClip(clip)
    Self.Fire(aiHandle, who, zone, 0)
    Int more = Self.HitsFor(who) - 1
    If more > 0
      SceneHits[slot] = more
      SceneZones[slot] = zone
      Self.StartTimer(PulseSeconds, PulseTimer)
    EndIf
  ElseIf !X2357LiquidOverlay.PrivateClip(clip)
    Self.ArmStageHit(slot, clip)
  EndIf
EndFunction

Function OnSceneEnd(Int aiHandle)
  Self.ExpireScene(aiHandle)
  Self.ArmSweep()
  Int slot = Self.SlotFor(aiHandle, False)
  If slot < 0
    Return
  EndIf
  SceneDue[slot] = 0.0
  If SceneStates[slot] == 1
    SceneStates[slot] = 2
    Actor[] who = OSF.GetSceneParticipants(aiHandle)
    Self.Fire(aiHandle, who, ZoneFace + ZoneForced + 100, 0)
    ; rows made here follow the same end rule as every other row of this scene
    Self.ExpireScene(aiHandle)
  EndIf
  SceneHandles[slot] = 0
  SceneStates[slot] = 0
  SceneHits[slot] = 0
EndFunction

; ---- stage hits, for scenes with no finish clip ---------------------------------------------------

Function ArmStageHit(Int aiSlot, String asClip)
  SceneDue[aiSlot] = Utility.GetCurrentRealTime() + StageHitSeconds
  SceneZones[aiSlot] = X2357LiquidOverlay.ZoneForPack(asClip)
  Self.ScheduleStage()
EndFunction

; One timer for all scene slots, set to the soonest hit.
Function ScheduleStage()
  Float soonest = 0.0
  Int k = 0
  While k < SlotCount
    If SceneDue[k] > 0.0 && (soonest == 0.0 || SceneDue[k] < soonest)
      soonest = SceneDue[k]
    EndIf
    k += 1
  EndWhile
  If soonest > 0.0
    Float wait = soonest - Utility.GetCurrentRealTime()
    If wait < 0.5
      wait = 0.5
    EndIf
    Self.StartTimer(wait, StageTimer)
  EndIf
EndFunction

; The first hit of a scene follows the clip. Later hits spread like the later hits of a finish.
Function StageHit()
  Float now = Utility.GetCurrentRealTime()
  Int k = 0
  While k < SlotCount
    If SceneDue[k] > 0.0 && now >= SceneDue[k] - 0.25
      SceneDue[k] = 0.0
      If SceneHandles[k] != 0
        Int hit = 0
        If SceneStates[k] == 2
          hit = 1
        EndIf
        SceneStates[k] = 2
        Self.Log("scene " + SceneHandles[k] + " stage hit " + hit + " zone " + SceneZones[k])
        Self.Fire(SceneHandles[k], OSF.GetSceneParticipants(SceneHandles[k]), SceneZones[k], hit)
      EndIf
    EndIf
    k += 1
  EndWhile
  Self.ScheduleStage()
EndFunction

; Papyrus string compares ignore case but FindStr may not, and the string pool can return any casing
; (AISS measured scene_phase=Active against a lowercase literal), so each token is tried in both forms.
Bool Function Has(String s, String a, String b) Global
  Return CassiopeiaPapyrusExtender.FindStr(s, a) >= 0 || CassiopeiaPapyrusExtender.FindStr(s, b) >= 0
EndFunction

; The folders are the gate: every clip under them belongs to an adult-only scene. Fails closed on an unknown string.
; x2357/private_ covers private_c, _g, _m, _mp, _p, _x and _y. A file NAMED private_ elsewhere, custom/private_briefing.af, is not one.
Bool Function AdultClip(String asClip) Global
  If asClip == ""
    Return False
  EndIf
  If X2357LiquidOverlay.Has(asClip, "x2357/private_", "x2357\\private_")
    Return True
  EndIf
  If X2357LiquidOverlay.Has(asClip, "Animations/GE/", "animations/ge/") || X2357LiquidOverlay.Has(asClip, "Animations\\GE\\", "animations\\ge\\")
    Return True
  EndIf
  If X2357LiquidOverlay.Has(asClip, "SnuSnuField", "snusnufield")
    ; snusnu.kissing clips are k0F.glb and so on; a kiss must stay clothed and clean
    If X2357LiquidOverlay.Has(asClip, "Field/k", "field/k") || X2357LiquidOverlay.Has(asClip, "Field\\k", "field\\k")
      Return False
    EndIf
    Return True
  EndIf
  Return False
EndFunction

Bool Function PrivateClip(String asClip) Global
  Return X2357LiquidOverlay.Has(asClip, "x2357/private_", "x2357\\private_")
EndFunction

; All finished private scenes end on a clip named f_*. GE and Snu Snu have no finish stage.
Bool Function FinishClip(String asClip) Global
  Return X2357LiquidOverlay.Has(asClip, "x2357/private_", "x2357\\private_") && X2357LiquidOverlay.Has(asClip, "/f_", "\\f_")
EndFunction

Bool Function Pos(String asClip, String asToken) Global
  Return X2357LiquidOverlay.Has(asClip, "/f_" + asToken, "\\f_" + asToken)
EndFunction

; f_<pos>_<fin>: the token after f_ names the position. Table drawn from the last act tag of every private scene
; (tools/finish_table.py). The match is anchored on f_ so f_rmate1_rdog reads as rmate, not as rdog.
; 2026-11-05: the two-women finishes (ffchest, ffside, ffstack, fflap), fingers and smiss were added. They follow the nearest existing position (chest, side, stack, lounge,
; cunni, miss). fflow and fffin stay on zone 0, any region: their names and scene tags (act:twowomen only) do not say where they finish.
Int Function ZoneForClip(String c) Global
  If X2357LiquidOverlay.Pos(c, "breast")
    Return 12   ; ZoneChest + ZoneForced, always a chest look
  EndIf
  If X2357LiquidOverlay.Pos(c, "kneel")
    Return 11   ; ZoneFace + ZoneForced
  EndIf
  If X2357LiquidOverlay.Pos(c, "ffchest")
    Return 12   ; ZoneChest + ZoneForced, named for it
  EndIf
  ; before "stand": stand2 is two standing couples, not the standing oral finish
  If X2357LiquidOverlay.Pos(c, "stand2") || X2357LiquidOverlay.Pos(c, "wstand") || X2357LiquidOverlay.Pos(c, "wdog") || X2357LiquidOverlay.Pos(c, "stack3") || X2357LiquidOverlay.Pos(c, "asidestack") || X2357LiquidOverlay.Pos(c, "asideside")
    Return 3
  EndIf
  If X2357LiquidOverlay.Pos(c, "cow") || X2357LiquidOverlay.Pos(c, "wcow") || X2357LiquidOverlay.Pos(c, "miss") || X2357LiquidOverlay.Pos(c, "line3") || X2357LiquidOverlay.Pos(c, "lounge3") || X2357LiquidOverlay.Pos(c, "asidedouble")
    Return 4
  EndIf
  If X2357LiquidOverlay.Pos(c, "blow") || X2357LiquidOverlay.Pos(c, "stand") || X2357LiquidOverlay.Pos(c, "spit") || X2357LiquidOverlay.Pos(c, "rest")
    Return 1
  EndIf
  If X2357LiquidOverlay.Pos(c, "hrest") || X2357LiquidOverlay.Pos(c, "khands") || X2357LiquidOverlay.Pos(c, "shands") || X2357LiquidOverlay.Pos(c, "pile")
    Return 2
  EndIf
  If X2357LiquidOverlay.Pos(c, "rmate")
    Return 4
  EndIf
  If X2357LiquidOverlay.Pos(c, "cdog") || X2357LiquidOverlay.Pos(c, "rdog") || X2357LiquidOverlay.Pos(c, "sdog") || X2357LiquidOverlay.Pos(c, "srdog") || X2357LiquidOverlay.Pos(c, "dog") || X2357LiquidOverlay.Pos(c, "rspoon") || X2357LiquidOverlay.Pos(c, "rrev") || X2357LiquidOverlay.Pos(c, "side") || X2357LiquidOverlay.Pos(c, "stack") || X2357LiquidOverlay.Pos(c, "ffside") || X2357LiquidOverlay.Pos(c, "ffstack")
    Return 3
  EndIf
  If X2357LiquidOverlay.Pos(c, "clotus") || X2357LiquidOverlay.Pos(c, "slotus") || X2357LiquidOverlay.Pos(c, "cmiss") || X2357LiquidOverlay.Pos(c, "rcow") || X2357LiquidOverlay.Pos(c, "collapse") || X2357LiquidOverlay.Pos(c, "dancer") || X2357LiquidOverlay.Pos(c, "double") || X2357LiquidOverlay.Pos(c, "aerial") || X2357LiquidOverlay.Pos(c, "line") || X2357LiquidOverlay.Pos(c, "lounge") || X2357LiquidOverlay.Pos(c, "smiss") || X2357LiquidOverlay.Pos(c, "fflap") || X2357LiquidOverlay.Pos(c, "fingers")
    Return 4
  EndIf
  If X2357LiquidOverlay.Pos(c, "cunni") || X2357LiquidOverlay.Pos(c, "scun") || X2357LiquidOverlay.Pos(c, "sitcunni")
    Return 4
  EndIf
  Return 0
EndFunction

; GE names the position in the file name. Snu Snu numbers its clips: 1 69, 2 missionary, 3 cowgirl, 4 rimjob, 5 prone, 6 standing,
; 7 doggy, 8 reverse cowgirl, 9 blowjob, d0 doggy collapse, d1 cowgirl collapse. Zone 0 for anything not named here.
Bool Function Snu(String c, String asToken) Global
  Return X2357LiquidOverlay.Has(c, "Field/" + asToken, "field/" + asToken)
EndFunction

Int Function ZoneForPack(String c) Global
  If X2357LiquidOverlay.Has(c, "Blowjob", "blowjob") || X2357LiquidOverlay.Has(c, "SuckBalls", "suckballs") || X2357LiquidOverlay.Snu(c, "9") || X2357LiquidOverlay.Snu(c, "1") || X2357LiquidOverlay.Snu(c, "4")
    Return 1
  EndIf
  If X2357LiquidOverlay.Has(c, "Handjob", "handjob")
    Return 2
  EndIf
  ; before Cowgirl, which it contains
  If X2357LiquidOverlay.Has(c, "ReverseCowgirl", "reversecowgirl") || X2357LiquidOverlay.Has(c, "Doggy", "doggy") || X2357LiquidOverlay.Has(c, "Facedown", "facedown") || X2357LiquidOverlay.Has(c, "FaceDown", "facedown") || X2357LiquidOverlay.Has(c, "Spoon", "spoon") || X2357LiquidOverlay.Snu(c, "5") || X2357LiquidOverlay.Snu(c, "7") || X2357LiquidOverlay.Snu(c, "8") || X2357LiquidOverlay.Snu(c, "d0")
    Return 3
  EndIf
  If X2357LiquidOverlay.Has(c, "Missionary", "missionary") || X2357LiquidOverlay.Has(c, "Cowgirl", "cowgirl") || X2357LiquidOverlay.Has(c, "PowerBomb", "powerbomb") || X2357LiquidOverlay.Has(c, "Scissors", "scissors") || X2357LiquidOverlay.Has(c, "DoublePenetration", "doublepenetration") || X2357LiquidOverlay.Has(c, "DoubleVaginal", "doublevaginal") || X2357LiquidOverlay.Has(c, "Standing", "standing") || X2357LiquidOverlay.Snu(c, "2") || X2357LiquidOverlay.Snu(c, "3") || X2357LiquidOverlay.Snu(c, "6") || X2357LiquidOverlay.Snu(c, "d1")
    Return 4
  EndIf
  Return 0
EndFunction

; ---- firing -------------------------------------------------------------------------------------

; aiZone: zone code, + ZoneForced to force it, + 100 for the scene-end path, which allows one face look and no second.
; aiHit: 0 for the first hit of a finish, 1 for a later one.
Function Fire(Int aiHandle, Actor[] akWho, Int aiZone, Int aiHit)
  If !akWho || akWho.Length == 0
    Self.Log("scene " + aiHandle + " fire: empty roster")
    Return
  EndIf
  Int count = 0
  Actor lastPass = None
  Int i = 0
  While i < akWho.Length
    Actor a = akWho[i]
    If X2357LiquidOverlay.ActorIsAdultHuman(a)
      lastPass = a
      If a.GetLeveledActorBase().GetSex() == 1 && count < MaxTargets
        Self.DressFor(a, aiHandle, aiZone, aiHit)
        count += 1
      EndIf
    Else
      Self.Log("scene " + aiHandle + " refused " + a + " by the adult gate")
    EndIf
    i += 1
  EndWhile
  If count == 0 && lastPass
    Self.DressFor(lastPass, aiHandle, aiZone, aiHit)
  EndIf
EndFunction

; Men in the scene, plus 0 or 1. Always at least one hit.
Int Function HitsFor(Actor[] akWho)
  If DiagnosticBuild
    Return MaxHits
  EndIf
  Int men = 0
  Int i = 0
  While i < akWho.Length
    If akWho[i] != None && akWho[i].GetLeveledActorBase().GetSex() == 0
      men += 1
    EndIf
    i += 1
  EndWhile
  Int n = men + Utility.RandomInt(0, 1)
  If n < 1
    Return 1
  ElseIf n > MaxHits
    Return MaxHits
  EndIf
  Return n
EndFunction

; Lands the next hit of every finish still running. Reads the roster each time, so a scene that is gone lands nothing.
Function Pulse()
  Bool again = False
  Int k = 0
  While k < SlotCount
    If SceneHits[k] > 0
      Actor[] who = None
      If SceneHandles[k] != 0
        who = OSF.GetSceneParticipants(SceneHandles[k])
      EndIf
      If !who || who.Length == 0
        SceneHits[k] = 0
      Else
        SceneHits[k] = SceneHits[k] - 1
        Self.Fire(SceneHandles[k], who, SceneZones[k], 1)
        If SceneHits[k] > 0
          again = True
        EndIf
      EndIf
    EndIf
    k += 1
  EndWhile
  If again
    Self.StartTimer(PulseSeconds, PulseTimer)
  EndIf
EndFunction

Function DressFor(Actor akActor, Int aiHandle, Int aiZone, Int aiHit)
  Bool sceneEnd = aiZone >= 100
  If sceneEnd
    aiZone -= 100
  EndIf
  Bool forced = aiZone >= ZoneForced
  Int zone = aiZone
  If forced
    zone -= ZoneForced
  EndIf
  ; f_breast stays on the chest and the scene-end path on the face; everything else spreads from the second hit on
  Bool keepZone = sceneEnd || aiZone == ZoneChest + ZoneForced
  If !keepZone && aiHit > 0
    Int open = Self.OpenRegion(akActor)
    If open >= 0
      zone = Self.ZoneForRegion(open, zone)
    Else
      zone = ZoneAny
    EndIf
  ElseIf !forced && zone != ZoneAny && Utility.RandomInt(0, 99) >= PreferPercent
    zone = ZoneAny
  EndIf
  Int code = Self.DrawItem(zone)
  Int region = X2357LiquidOverlay.RegionOf(code)
  Int layer = Self.FreeLayer(akActor, region)
  If layer < 0
    ; both slots of this region are taken: the new look replaces one, a light one first
    Int row = Self.SwapRow(akActor, region)
    layer = LedgerCode[row] / ItemCount
    Self.Teardown(row)
  EndIf
  Float until = Utility.GetCurrentRealTime() + MaxSeconds
  Self.TryEquip(akActor, Self.ItemForCode(code, layer), until, aiHandle, code + layer * ItemCount, "hit " + aiHit + " item " + code + " layer " + layer + " zone " + aiZone)
  Self.RefreshRows(akActor, aiHandle, until)
EndFunction

; A new hit starts the cap again for every look this actor still wears from this scene, so a stack lives MaxSeconds after the latest hit and its first look does not run out
; while later ones keep landing. Only ever later: a row already shortened to EndDelaySeconds is never pushed out, and no hit fires after a scene end.
Function RefreshRows(Actor akActor, Int aiHandle, Float afUntil)
  Int i = 0
  While i < LedgerCount
    If LedgerActors[i] == akActor && LedgerScene[i] == aiHandle && LedgerExpiry[i] < afUntil
      LedgerExpiry[i] = afUntil
    EndIf
    i += 1
  EndWhile
EndFunction

; item 0..21 -> region 0 face, 1 chest, 2 lower
Int Function RegionOf(Int aiCode) Global
  Int look = (aiCode % 22) / 2
  If look <= 4
    Return 0
  ElseIf look <= 7
    Return 1
  EndIf
  Return 2
EndFunction

Int Function CountRows(Actor akActor, Int aiRegion)
  Int n = 0
  Int i = 0
  While i < LedgerCount
    If LedgerActors[i] == akActor && LedgerCode[i] >= 0 && X2357LiquidOverlay.RegionOf(LedgerCode[i]) == aiRegion
      n += 1
    EndIf
    i += 1
  EndWhile
  Return n
EndFunction

; An empty region first, from a random start, then one with a second layer free. -1 when all are full.
Int Function OpenRegion(Actor akActor)
  Int start = Utility.RandomInt(0, 2)
  Int need = 0
  While need < 2
    Int n = 0
    While n < 3
      Int r = (start + n) % 3
      If Self.CountRows(akActor, r) == need
        Return r
      EndIf
      n += 1
    EndWhile
    need += 1
  EndWhile
  Return -1
EndFunction

; aiPrefer keeps a lower hit on the side the clip faces.
Int Function ZoneForRegion(Int aiRegion, Int aiPrefer)
  If aiRegion == 0
    Return ZoneFace
  ElseIf aiRegion == 1
    Return ZoneChest
  EndIf
  If aiPrefer == ZoneBack || aiPrefer == ZoneFront
    Return aiPrefer
  EndIf
  If Utility.RandomInt(0, 1) == 0
    Return ZoneFront
  EndIf
  Return ZoneBack
EndFunction

; 0 or 1, the layer of this region the actor is not wearing. -1 when both are worn.
Int Function FreeLayer(Actor akActor, Int aiRegion)
  Bool first = False
  Bool second = False
  Int i = 0
  While i < LedgerCount
    If LedgerActors[i] == akActor && LedgerCode[i] >= 0 && X2357LiquidOverlay.RegionOf(LedgerCode[i]) == aiRegion
      If LedgerCode[i] >= ItemCount
        second = True
      Else
        first = True
      EndIf
    EndIf
    i += 1
  EndWhile
  If !first
    Return 0
  ElseIf !second
    Return 1
  EndIf
  Return -1
EndFunction

; The row a full region gives up: a light one if there is one.
Int Function SwapRow(Actor akActor, Int aiRegion)
  Int best = -1
  Int i = 0
  While i < LedgerCount
    If LedgerActors[i] == akActor && LedgerCode[i] >= 0 && X2357LiquidOverlay.RegionOf(LedgerCode[i]) == aiRegion
      If best < 0 || (LedgerCode[i] % 22) % 2 == 0
        best = i
      EndIf
    EndIf
    i += 1
  EndWhile
  Return best
EndFunction

Int Function ZoneLow(Int aiZone)
  If aiZone == ZoneChest
    Return 5
  ElseIf aiZone == ZoneBack
    Return 9
  ElseIf aiZone == ZoneFront
    Return 8
  EndIf
  Return 0
EndFunction

Int Function ZoneHigh(Int aiZone)
  If aiZone == ZoneFace
    Return 4
  ElseIf aiZone == ZoneChest
    Return 7
  ElseIf aiZone == ZoneBack || aiZone == ZoneFront
    Return 10
  EndIf
  Return LookCount - 1
EndFunction

; Lower front draws lower1 or lower3, lower back draws lower2 or lower3.
Bool Function ZoneAllows(Int aiZone, Int aiCode)
  Int look = aiCode / 2
  If look < Self.ZoneLow(aiZone) || look > Self.ZoneHigh(aiZone)
    Return False
  EndIf
  Return !(aiZone == ZoneFront && look == 9)
EndFunction

; The cycle bag: a random unused item this zone allows, and when none is left the zone's items all come back.
Int Function DrawItem(Int aiZone)
  Int free = 0
  Int i = 0
  While i < ItemCount
    If ItemUsed[i] == 0 && Self.ZoneAllows(aiZone, i)
      free += 1
    EndIf
    i += 1
  EndWhile
  If free == 0
    i = 0
    While i < ItemCount
      If Self.ZoneAllows(aiZone, i)
        ItemUsed[i] = 0
        free += 1
      EndIf
      i += 1
    EndWhile
  EndIf
  Int skip = Utility.RandomInt(0, free - 1)
  i = 0
  While i < ItemCount
    If ItemUsed[i] == 0 && Self.ZoneAllows(aiZone, i)
      If skip == 0
        ItemUsed[i] = 1
        Return i
      EndIf
      skip -= 1
    EndIf
    i += 1
  EndWhile
  Return 0
EndFunction

Form Function ItemForCode(Int aiCode, Int aiLayer)
  If aiLayer == 1
    Return Game.GetFormFromFile(ArmoLayer2 + aiCode, X2357LiquidOverlay.Plugin())
  EndIf
  Return Game.GetFormFromFile(ArmoBase + aiCode, X2357LiquidOverlay.Plugin())
EndFunction

; look 0..10, strength 0 light 1 heavy. One ARMO for both sexes: its ARMA names a male and a female NIF.
Form Function ItemFor(Int aiLook, Int aiStrength)
  Return Game.GetFormFromFile(ArmoBase + aiLook * 2 + aiStrength, X2357LiquidOverlay.Plugin())
EndFunction

FormList Function ItemList()
  Return Game.GetFormFromFile(ItemListId, X2357LiquidOverlay.Plugin()) as FormList
EndFunction

; ---- the only place an item goes on -------------------------------------------------------------

Bool Function ActorIsAdultHuman(Actor akActor) Global
  If akActor == None
    Return False
  EndIf
  If akActor.IsChild()
    Return False
  EndIf
  Race actorRace = akActor.GetRace()
  If actorRace == None
    Return False
  EndIf
  Race human = Game.GetFormFromFile(0x347D, "Starfield.esm") as Race
  If human == None
    Return False
  EndIf
  Return actorRace == human
EndFunction

Bool Function TryEquip(Actor akActor, Form akItem, Float afUntil, Int aiScene, Int aiCode, String asWhat)
  If !X2357LiquidOverlay.ActorIsAdultHuman(akActor)
    Self.Log("refused by the adult gate: " + akActor)
    Return False
  EndIf
  If akItem == None
    Self.Log("no item for " + asWhat + ": plugin lookup failed")
    Return False
  EndIf
  If !LedgerActors
    ; a console test can run before OnQuestInit has; the arrays must exist before the ledger write
    Self.MakeArrays()
  EndIf
  Int row = Self.FreeRow()
  ; claim the row before any native call, so a teardown can never miss an item that went on
  LedgerActors[row] = akActor
  LedgerItems[row] = akItem
  LedgerExpiry[row] = afUntil
  LedgerScene[row] = aiScene
  LedgerRetries[row] = 0
  LedgerCode[row] = aiCode
  Self.Remember(akActor)
  Self.KeepRegister(akItem)
  akActor.AddItem(akItem, 1, True)
  akActor.EquipItem(akItem, False, True)
  Self.Log("equipped " + asWhat + " on " + akActor + " row " + row)
  Self.StartTick()
  Return True
EndFunction

Function Remember(Actor akActor)
  If Touched.Find(akActor) >= 0
    Return
  EndIf
  Touched[TouchedNext] = akActor
  TouchedNext = (TouchedNext + 1) % TouchedCount
EndFunction

; ---- AISS keep-worn registry --------------------------------------------------------------------
; AISS (commit b6e35502 and later) leaves a registered item on through its scene strip and leaves it out of the list it equips again at the redress.
; An item is registered only while a ledger row holds it, so with no mark worn the registry is empty and AISS strips exactly as it always did.
; AISS missing, or its quest not found: the calls are skipped. An AISS older than that commit has no such function, which Papyrus logs as an error and carries on.
Function KeepRegister(Form akItem)
  If akItem == None
    Return
  EndIf
  User:x2357aissquestscript aiss = Game.GetFormFromFile(AissQuestId, "x2357aiss.esm") as User:x2357aissquestscript
  If aiss
    aiss.RegisterKeepWorn(akItem)
  EndIf
EndFunction

; Called after the row is cleared. Another row (another actor) may still wear the same item, and the registry is by item, so it stays registered then.
Function KeepRelease(Form akItem)
  If akItem == None || LedgerItems.Find(akItem) >= 0
    Return
  EndIf
  User:x2357aissquestscript aiss = Game.GetFormFromFile(AissQuestId, "x2357aiss.esm") as User:x2357aissquestscript
  If aiss
    aiss.UnregisterKeepWorn(akItem)
  EndIf
EndFunction

; A free row, or the one closest to expiry after tearing it down. Bounded; never overwrites a live row.
Int Function FreeRow()
  Int i = 0
  Int soonest = 0
  While i < LedgerCount
    If LedgerActors[i] == None
      Return i
    EndIf
    If LedgerExpiry[i] < LedgerExpiry[soonest]
      soonest = i
    EndIf
    i += 1
  EndWhile
  Self.Teardown(soonest)
  Return soonest
EndFunction

; ---- the only place a row comes off -------------------------------------------------------------

Function Teardown(Int aiRow)
  Actor a = LedgerActors[aiRow]
  Form item = LedgerItems[aiRow]
  LedgerActors[aiRow] = None
  LedgerItems[aiRow] = None
  LedgerExpiry[aiRow] = 0.0
  LedgerScene[aiRow] = 0
  LedgerRetries[aiRow] = 0
  LedgerCode[aiRow] = -1
  Self.KeepRelease(item)
  If a == None || item == None
    Return
  EndIf
  a.UnequipItem(item, False, True)
  a.RemoveItem(item, -1, True)
  Self.Log("removed row " + aiRow + " from " + a)
EndFunction

; An adult scene takes over what its participants still wear, so the marks stack across scenes. The tick puts back
; anything the new scene's strip took off, and the row ends with this scene.
Function AdoptRows(Actor[] akWho, Int aiHandle)
  Float until = Utility.GetCurrentRealTime() + MaxSeconds
  Int i = 0
  While i < LedgerCount
    If LedgerActors[i] != None && LedgerScene[i] != aiHandle && akWho.Find(LedgerActors[i]) >= 0
      LedgerScene[i] = aiHandle
      LedgerExpiry[i] = until
      LedgerRetries[i] = 0
      Self.Log("row " + i + " carried into scene " + aiHandle)
    EndIf
    i += 1
  EndWhile
EndFunction

Function ClearOlderScenes(Actor[] akWho, Int aiHandle)
  Int i = 0
  While i < akWho.Length
    Int row = -1
    If akWho[i] != None
      row = LedgerActors.Find(akWho[i])
    EndIf
    While row >= 0
      If LedgerScene[row] == aiHandle
        row = -1
      Else
        Self.Teardown(row)
        row = LedgerActors.Find(akWho[i])
      EndIf
    EndWhile
    i += 1
  EndWhile
EndFunction

; The scene ended: its rows end EndDelaySeconds from now, or sooner if already due, and the tick stops equipping them.
Function ExpireScene(Int aiHandle)
  Float due = Utility.GetCurrentRealTime() + Self.EndDelay()
  Int i = 0
  While i < LedgerCount
    If LedgerScene[i] == aiHandle && LedgerActors[i] != None
      LedgerRetries[i] = MaxRetries
      If LedgerExpiry[i] > due
        LedgerExpiry[i] = due
      EndIf
    EndIf
    i += 1
  EndWhile
EndFunction

Function ArmSweep()
  Int i = 0
  While i < TouchedCount
    If Touched[i] != None
      SweepUntil = Utility.GetCurrentRealTime() + Self.EndDelay() + 25.0
      Self.StartTick()
      Return
    EndIf
    i += 1
  EndWhile
EndFunction

; Removes every overlay item from one actor. Worn ones are unequipped first.
Function ClearActor(Actor akActor, FormList akList)
  If akActor == None || akList == None
    Return
  EndIf
  If akActor.GetItemCount(akList as Form) <= 0
    Return
  EndIf
  Int i = 0
  Int n = akList.GetSize()
  While i < n
    Form item = akList.GetAt(i)
    If akActor.GetItemCount(item) > 0
      akActor.UnequipItem(item, False, True)
      akActor.RemoveItem(item, -1, True)
      Self.Log("swept " + item + " from " + akActor)
    EndIf
    i += 1
  EndWhile
EndFunction

Function SweepAll()
  Self.MakeArrays()
  Int i = 0
  While i < SlotCount
    SceneHits[i] = 0
    SceneDue[i] = 0.0
    i += 1
  EndWhile
  i = 0
  While i < LedgerCount
    If LedgerActors[i] != None
      Self.Teardown(i)
    EndIf
    i += 1
  EndWhile
  FormList list = Self.ItemList()
  Self.ClearActor(Game.GetPlayer(), list)
  i = 0
  While i < TouchedCount
    Self.ClearActor(Touched[i], list)
    i += 1
  EndWhile
EndFunction

; ---- tick: runs only while something is live ----------------------------------------------------

Function StartTick()
  If !TickRunning
    TickRunning = True
    Self.StartTimer(TickSeconds, TickTimer)
  EndIf
EndFunction

Event OnTimer(Int aiTimerID)
  If aiTimerID == PulseTimer
    Self.Pulse()
    Return
  EndIf
  If aiTimerID == StageTimer
    Self.StageHit()
    Return
  EndIf
  If aiTimerID != TickTimer
    Return
  EndIf
  If Utility.IsGameMenuPaused()
    Self.StartTimer(TickSeconds, TickTimer)
    Return
  EndIf
  Float now = Utility.GetCurrentRealTime()
  Bool live = False
  Int i = 0
  While i < LedgerCount
    If LedgerActors[i] != None
      If now >= LedgerExpiry[i]
        Self.Teardown(i)
      Else
        live = True
        Self.CheckWorn(i)
      EndIf
    EndIf
    i += 1
  EndWhile
  If now < SweepUntil
    live = True
    Self.SweepStrays()
  EndIf
  If live
    Self.StartTimer(TickSeconds, TickTimer)
  Else
    TickRunning = False
  EndIf
EndEvent

Function CheckWorn(Int aiRow)
  Actor a = LedgerActors[aiRow]
  Form item = LedgerItems[aiRow]
  If a == None || item == None || a.IsEquipped(item)
    Return
  EndIf
  If LedgerRetries[aiRow] >= MaxRetries
    Self.Log("row " + aiRow + " on " + a + " not worn after " + MaxRetries + " retries")
    Return
  EndIf
  LedgerRetries[aiRow] = LedgerRetries[aiRow] + 1
  If !X2357LiquidOverlay.ActorIsAdultHuman(a)
    Self.Log("refused by the adult gate on retry: " + a)
    Self.Teardown(aiRow)
    Return
  EndIf
  Self.Log("row " + aiRow + " on " + a + " not worn, equipping again, try " + LedgerRetries[aiRow])
  Self.KeepRegister(item)
  If a.GetItemCount(item) <= 0
    a.AddItem(item, 1, True)
  EndIf
  a.EquipItem(item, False, True)
EndFunction

; Overlay items on an actor with no ledger row got there through someone's redress list.
Function SweepStrays()
  FormList list = Self.ItemList()
  Int i = 0
  While i < TouchedCount
    Actor a = Touched[i]
    If a != None && LedgerActors.Find(a) < 0
      Self.ClearActor(a, list)
    ElseIf a != None
      Self.ClearStrays(a, list)
    EndIf
    i += 1
  EndWhile
EndFunction

; An actor with live rows who also holds a shell no row owns: a swapped-out look put back by a redress.
Function ClearStrays(Actor akActor, FormList akList)
  If akList == None
    Return
  EndIf
  Int rows = 0
  Int r = 0
  While r < LedgerCount
    If LedgerActors[r] == akActor
      rows += 1
    EndIf
    r += 1
  EndWhile
  If akActor.GetItemCount(akList as Form) <= rows
    Return
  EndIf
  Int i = 0
  Int n = akList.GetSize()
  While i < n
    Form item = akList.GetAt(i)
    If akActor.GetItemCount(item) > 0
      Bool owned = False
      r = 0
      While r < LedgerCount
        If LedgerActors[r] == akActor && LedgerItems[r] == item
          owned = True
        EndIf
        r += 1
      EndWhile
      If !owned
        akActor.UnequipItem(item, False, True)
        akActor.RemoveItem(item, -1, True)
        Self.Log("swept stray " + item + " from " + akActor)
      EndIf
    EndIf
    i += 1
  EndWhile
EndFunction

; ---- console test hooks: cgf "X2357LiquidOverlay.TestSolid" 0 -------------------------------------

X2357LiquidOverlay Function Q() Global
  Return Game.GetFormFromFile(0x800, X2357LiquidOverlay.Plugin()) as X2357LiquidOverlay
EndFunction

; Console-selected actor, else the nearest actor to the player. Never the player unless selected.
Actor Function TestTarget() Global
  Actor a = CassiopeiaPapyrusExtender.GetConsoleRef() as Actor
  If a == None
    a = Game.FindClosestActorFromRef(Game.GetPlayer() as ObjectReference, 8.0)
  EndIf
  Return a
EndFunction

; aiZone 0 chest, 1 lower, 2 face. Solid opaque shell, no translucent material. 40 seconds.
Function TestSolid(Int aiZone) Global
  X2357LiquidOverlay q = Q()
  Form item = Game.GetFormFromFile(q.TestBaseId() + aiZone, X2357LiquidOverlay.Plugin())
  q.TestOn(TestTarget(), item, "solid zone " + aiZone)
EndFunction

; aiLook 0..10, aiStrength 0 light, 1 heavy. 40 seconds.
Function TestLook(Int aiLook, Int aiStrength) Global
  X2357LiquidOverlay q = Q()
  q.TestOn(TestTarget(), q.ItemFor(aiLook, aiStrength), "test look " + aiLook + " strength " + aiStrength)
EndFunction

; The same look on layer 2, its own biped slot. 40 seconds.
Function TestLook2(Int aiLook, Int aiStrength) Global
  X2357LiquidOverlay q = Q()
  q.TestOn(TestTarget(), q.ItemForCode(aiLook * 2 + aiStrength, 1), "test layer 2 look " + aiLook + " strength " + aiStrength)
EndFunction

Int Function TestBaseId()
  Return TestBase
EndFunction

Function TestOn(Actor akActor, Form akItem, String asWhat)
  Self.TryEquip(akActor, akItem, Utility.GetCurrentRealTime() + 40.0, -1, -1, asWhat)
EndFunction

; How long marks last after a scene ends, which is what the player sees. The owner's setting (2026-11-06), changed in game with the console command
;   cgf "X2357LiquidOverlay.SetMinutes" 2        two minutes. 0 puts back the default (EndDelaySeconds, 5 minutes). Kept between 30 seconds and MaxSeconds (15 minutes).
; It is a script variable, so it stays in the save. The sweep after a scene lasts this long plus 25 s, which keeps it above the delay as it must be.
Float Function EndDelay()
  If EndDelayChosen > 0.0
    Return EndDelayChosen
  EndIf
  Return EndDelaySeconds
EndFunction

Function ChooseEndDelay(Float afSeconds)
  If afSeconds <= 0.0
    EndDelayChosen = 0.0
  ElseIf afSeconds < 30.0
    EndDelayChosen = 30.0
  ElseIf afSeconds > MaxSeconds
    EndDelayChosen = MaxSeconds
  Else
    EndDelayChosen = afSeconds
  EndIf
  Self.Log("clear time after a scene: " + Self.EndDelay() + " s")
  Debug.Notification("X2357 Liquid Overlay: marks clear " + (Self.EndDelay() / 60.0) + " min after a scene")
EndFunction

Function SetMinutes(Float afMinutes) Global
  X2357LiquidOverlay q = Q()
  If !q
    Debug.Trace("[X2357LO] SetMinutes: quest not found")
    Return
  EndIf
  q.ChooseEndDelay(afMinutes * 60.0)
EndFunction

Function StopAll() Global
  Q().SweepAll()
EndFunction

Function Status() Global
  X2357LiquidOverlay q = Q()
  If !q
    Debug.Trace("[X2357LO] status: quest not found")
    Return
  EndIf
  q.Report()
EndFunction

Function Report()
  Int rows = 0
  Int i = 0
  While i < LedgerCount
    If LedgerActors[i] != None
      rows += 1
      Debug.Trace("[X2357LO] row " + i + " " + LedgerActors[i] + " item " + LedgerItems[i] + " worn " + LedgerActors[i].IsEquipped(LedgerItems[i]) + " retries " + LedgerRetries[i])
    EndIf
    i += 1
  EndWhile
  Debug.Trace("[X2357LO] status: running " + Self.IsRunning() + " token " + Token + " OSF ready " + OSF.IsReady() + " rows " + rows)
  Debug.Notification("X2357LO token " + Token + " rows " + rows)
EndFunction
