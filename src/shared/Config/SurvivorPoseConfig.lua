--!strict
--[[
	SurvivorPoseConfig — every number behind the code-built survivor poses.

	Each client poses the OTHER survivors (SurvivorPoseController), solving every
	pose on the live rig with PoseRig; scripts/pose_previz.py reads this file to
	check and render the same poses offline; Hunter.lua and CameraController read
	the Hunter block. See docs/ARCHITECTURE.md, "Survivor poses".

	FORMAT IS A CONTRACT (pose_previz.py parses this file with regexes):
	  * one field per line, `Key = value,`, never a comment after the value;
	  * numbers are plain decimals, vectors `{ x, y, z }` on one line;
	  * pose fields at two tabs inside Poses, motion rows at two tabs inside
	    Motion, every other table one key per line at one tab.

	Angles are degrees, CFrame.Angles(x, y, z) in the PARENT segment's axes about
	the joint: +x swings a limb forward and tilts the trunk or head back, +y turns
	left, +z swings a right limb out and a left limb in. elbow* and knee* are
	bends. pelvis is the hip centre in the pose frame (x right, y up from the
	floor, z BACK; studs times standHeight / 3); trunk is the pelvis orientation
	in that frame (x 90 is flat on the back). r6_<field> replaces <field> on R6.
]]

local SurvivorPoseConfig = {}

SurvivorPoseConfig.Flags = table.freeze({
	Enabled = true,
	HoldCorpse = true,
	LocalNoCollide = true,
	HideBackKitLying = true,
	GroundPitch = true,
	WallFold = true,
	StudioLog = true,
})

SurvivorPoseConfig.Fit = table.freeze({
	FloorClearance = 0.04,
	LimbDipR15 = 0.25,
	LimbDipR6 = 0.35,
	FloorRayExtra = 2.5,
	PitDepth = 1.2,
	RefitTime = 0.25,
	RefitMove = 0.5,
	RefitFloor = 0.1,
	PitchMax = 15,
	PitchRate = 8,
	PitchRise = 2.5,
	FoldMargin = 0.3,
	FoldRate = 6,
	FoldKnee = 90,
	FoldHip = 45,
	FoldTrunkTo = 35,
	FoldNeck = 20,
	YawRate = 360,
	SpeedTau = 0.15,
	PartnerRefresh = 0.25,
	ChargerRange = 8,
	SmokerRange = 40,
	SmokerDragFar = 6.6,
	SmokerHoldNear = 6.3,
	SmokerDragSpeed = 6,
	SmokerHoldSpeed = 3,
	CarrySpeed = 12,
	CarryNear = 5.5,
	RescuerRange = 14.5,
	RescuerMatch = 0.02,
	HitDrop = 1.5,
	UnknownPinWait = 0.5,
	CorpseMaxDrift = 6,
	CorpseFirstSeenTilt = 30,
	ErrorCooldown = 5,
	ResolveRetry = 0.25,
	ResolveGiveUp = 10,
	NoCollideEvery = 0.5,
	SlideMax = 1.5,
	FoldHipMaxR6 = 75,
})

--[[ What the hang's numbers do is said where they are used, in PoseRig's
     measure and ledgeHang: GripUp, GripOut and HandGap for where the hands hold
     on, ChestGap for how near the wall the body hangs, LateSwing and LateReach
     for how much further off it the one-handed last seconds are. ]]
SurvivorPoseConfig.Ledge = table.freeze({
	Ray = 4.5,
	RayTop = 0.3,
	RayMid = 1.6,
	RayLow = 3.2,
	LipSearch = 0.8,
	LipProbeIn = 0.3,
	LipProbeUp = 1.5,
	FaceYawMax = 75,
	ChestGap = 0.16,
	HandGap = 0.05,
	GripUp = 0.15,
	GripOut = 0.5,
	FreeAhead = 0.6,
	ElbowBend = 8,
	ElbowMax = 140,
	PoleOut = 1,
	PoleBack = 0.4,
	LateBefore = 15,
	FinalBefore = 4,
	LateSwing = 0.4,
	LateReach = 0.75,
	FinalKick = 0.3,
	TrembleHz = 9,
	Tremble = 1,
	PullLift = 0.5,
	PullHip = -10,
	PullKnee = 50,
	ScrabbleMin = 2,
	ScrabbleMax = 3.5,
	ScrabbleLift = 0.3,
	ScrabbleShift = 0.25,
	ScrabbleTime = 0.25,
	ShiftMax = 4.5,
})

SurvivorPoseConfig.Downed = table.freeze({
	AimPitchMin = -25,
	AimPitchMax = 23,
	AimYaw = 25,
	AimIn = 0.08,
	AimHold = 1.2,
	AimOut = 0.6,
	RecoilSpeed = 30,
	RecoilDamping = 0.6,
	RecoilShoulder = 9,
	RecoilElbow = 4,
	RecoilNeck = -2,
	ReloadShoulder = { 10, 0, 20 },
	ReloadElbow = 95,
	ReloadWrist = { -30, 0, 0 },
	ReloadBlend = 0.2,
	ReviveFull = 0.6,
	RescuerYaw = 60,
	WeakFrom = 90,
	WeakTo = 150,
	WeakAim = -20,
	WeakTrunk = 6,
	WeakNeck = 10,
	BreathBW = { 2.5, 0.55, 0 },
	WritheMin = 5,
	WritheMax = 9,
	WritheRise = 0.6,
	WritheFall = 0.9,
	WritheHip = 18,
	WritheKnee = 30,
})

SurvivorPoseConfig.Hunter = table.freeze({
	FloorPin = true,
	Height = 2.2,
	Back = 1.1,
	Pitch = 65,
	Blend = 0.3,
	FloorRecheck = 0.5,
	Group = "Pinner",
	RestoreGroup = "Infected",
	ViewDrop = 3.3,
	ViewBack = 2.55,
	ViewPitchMin = 0,
	ViewPitchMax = 75,
	ViewYaw = 70,
	ViewClearance = 0.3,
})

SurvivorPoseConfig.Charger = table.freeze({
	CarryPelvis = { 0.55, 0.3, -1.5 },
	CarryRootHeight = 2.5,
	VictimOffset = { 0, 0.6, -3.4 },
	SlamPeriod = 1.1,
	SlamImpactAt = 0.6,
	SlamLiftEnd = 0.45,
	SlamLift = 0.8,
	SlamTrunk = -20,
	SlamHip = 20,
	SlamBounce = 0.12,
	SlamArms = 20,
	FreeRunAfter = 1.5,
})

--[[ ShowSpeed and ShowTurn are the lineup's: the steering a mannequin that
     stands still leans to, in studs a second, and how long its direction takes
     to go once round. ]]
SurvivorPoseConfig.Jockey = table.freeze({
	LeanForward = 0.5,
	LeanSide = 0.6,
	LeanMax = 6,
	ShowSpeed = 12,
	ShowTurn = 4,
	RiderOffset = { 0, 2, 0.7 },
})

--[[ The slide's legs point where the body is going and its chest where it
     faces: TravelYaw is the furthest the two part, about as far as a waist
     turns, and TravelRate how fast the legs follow, per second. Past TravelBack
     off the facing the body is going backward and the legs come round in front
     of it again (SurvivorPoseFit.travelTurn). The ground is felt for SlopeReach
     before and behind the root, and the legs lie along it up to SlopeMax;
     SlopeChest is the share of that the chest gives back, so a body going down
     a ramp is not thrown on its face. HoldTau smooths the run's sway out of the
     gun, in seconds. ShowTurn is the lineup's: how long a mannequin's legs take
     to swing out to one side, across to the other and back. ]]
SurvivorPoseConfig.Slide = table.freeze({
	TravelYaw = 50,
	TravelBack = 120,
	TravelRate = 14,
	SlopeReach = 1.6,
	SlopeMax = 30,
	SlopeRate = 14,
	SlopeChest = 0.6,
	HoldTau = 0.25,
	ShowTurn = 6,
})

--[[ A medkit. A body that has stood still for KneelAfter goes down on one knee for it,
     and one that walks faster than KneelTo is up again, between which it stays as it is.
     The shares of the use the hands do what in are HealPose's: Reach until the roll is
     out of the kit, From and To round the arm. ReachArm and ReachWaist are how much lower
     the arms and the back are while they are at the kit on the floor. ]]
SurvivorPoseConfig.Heal = table.freeze({
	KneelAfter = 0.3,
	KneelTo = 2,
	KneelFrom = 0.8,
	Reach = 0.33,
	From = 0.38,
	To = 0.8,
	ReachArm = -34,
	ReachWaist = -14,
})

SurvivorPoseConfig.Blend = table.freeze({
	ToDowned = 0.55,
	ToDownedVia = "Buckle",
	ToDownedViaAt = 0.3,
	PoseToDowned = 0.35,
	LedgeToDowned = 0.35,
	GetUp = 0.7,
	GetUpVia = "Kneel",
	GetUpViaAt = 0.5,
	ToLedge = 0.18,
	LedgeUp = 0.3,
	LedgeUpFrom = "KneeOnLip",
	ToHunter = 0.3,
	ToSmoker = 0.25,
	SmokerSwap = 0.35,
	ToCarry = 0.15,
	-- With the arm that drives them into the wall, and down it: Config/InfectedPoses/Charger, slam.
	CarryToPummel = 0.18,
	ToUpper = 0.25,
	UprightRelease = 0.35,
	ToSlide = 0.13,
	SlideUp = 0.2,
	ToHeal = 0.4,
	HealUp = 0.35,
	ToCorpse = 0.6,
	CorpseFromUpright = 0.55,
	Retarget = 0.25,
	SettleOmega = 18,
	SettleZeta = 0.45,
	SettleTrunk = 6,
	SettlePelvis = -0.05,
	DtMax = 0.1,
})

SurvivorPoseConfig.Jolt = table.freeze({
	HunterPin = { 0.18, -8, 0.12 },
	HunterFend = { 0, 6, 0.25 },
	SmokerDrag = { 0, 4, 0.15 },
	SmokerHold = { 0, 5, 0.15 },
	JockeyRide = { 0, -6, 0.12 },
	Struggle = { 0, -6, 0.12 },
})

SurvivorPoseConfig.R6Fold = table.freeze({
	ArmUpper = 0.728,
	ArmLower = 1.035,
	LegUpper = 0.829,
	LegLower = 1.171,
})

SurvivorPoseConfig.Lineup = table.freeze({
	Folder = "FL_PoseLineup",
	Bodies = "Bodies",
	Partners = "Partners",
	Props = "Props",
	PartnerLink = "FL_PosePartner",
})

SurvivorPoseConfig.Poses = table.freeze({
	Downed = table.freeze({
		anchor = "floor",
		mask = "full",
		face = "root",
		pelvis = { 0.1, 0.68, 0.2 },
		trunk = { 62, 18, 0 },
		waist = { -10, 0, 0 },
		neck = { -50, -18, 0 },
		shoulderR = { 32, 0, 8 },
		elbowR = 6,
		wristR = { -4, 0, 0 },
		shoulderL = { -61, 0, -16 },
		elbowL = 82,
		hipR = { 70, 0, 10 },
		kneeR = 100,
		ankleR = { 25, 0, 0 },
		hipL = { 29, 0, 8 },
		kneeL = 6,
		ankleL = { 10, 0, 0 },
		--[[ 36, not 44: R6's one-part leg cannot bend at the knee, so the raised
		     leg's foot stood 1.46 up with no wall at all, over the 1.2-stud cap
		     the wall fold keeps feet under. 36 brings the four single-wall cases
		     under it (scripts/pose_previz.py check 10). DownedRevive keeps the
		     same 8 degrees more. ]]
		r6_hipR = { 36, 0, 14 },
		r6_kneeR = 0,
	}),
	DownedRevive = table.freeze({
		anchor = "floor",
		mask = "full",
		face = "root",
		pelvis = { 0.1, 0.68, 0.2 },
		trunk = { 54, 18, 0 },
		waist = { -10, 0, 0 },
		neck = { -44, -18, 0 },
		shoulderR = { 24, 0, 10 },
		elbowR = 55,
		wristR = { -20, 0, 0 },
		shoulderL = { -61, 0, -16 },
		elbowL = 82,
		hipR = { 78, 0, 10 },
		kneeR = 100,
		ankleR = { 25, 0, 0 },
		hipL = { 37, 0, 8 },
		kneeL = 6,
		ankleL = { 10, 0, 0 },
		r6_hipR = { 44, 0, 14 },
		r6_kneeR = 0,
	}),
	Ledge = table.freeze({
		anchor = "ledge",
		mask = "full",
		face = "wall",
		arms = "ik",
		trunk = { -2, 0, 0 },
		waist = { 2, 0, 0 },
		neck = { 26, 0, 0 },
		hipR = { -8, 0, 5 },
		kneeR = 25,
		ankleR = { -20, 0, 0 },
		hipL = { -12, 0, -5 },
		kneeL = 12,
		ankleL = { -20, 0, 0 },
	}),
	LedgeLate = table.freeze({
		anchor = "ledge",
		mask = "full",
		face = "wall",
		arms = "ikR",
		trunk = { -2, 14, -6 },
		waist = { 2, 0, 0 },
		neck = { 26, 0, 0 },
		shoulderL = { 110, 0, -34 },
		elbowL = 40,
		hipR = { -8, 0, 5 },
		kneeR = 25,
		ankleR = { -20, 0, 0 },
		hipL = { -12, 0, -5 },
		kneeL = 12,
		ankleL = { -20, 0, 0 },
	}),
	HunterPin = table.freeze({
		anchor = "floor",
		mask = "full",
		face = "root",
		pelvis = { 0, 0.6, 0.2 },
		trunk = { 88, 0, 0 },
		waist = { 2, 0, 0 },
		neck = { -25, 0, 0 },
		shoulderR = { 80, 0, 8 },
		elbowR = 45,
		shoulderL = { 80, 0, -8 },
		elbowL = 45,
		hipR = { 40, 0, 6 },
		kneeR = 70,
		hipL = { 10, 0, -6 },
		kneeL = 20,
	}),
	HunterFend = table.freeze({
		anchor = "root",
		mask = "full",
		face = "root",
		pelvis = { 0, 1.9, 0.45 },
		trunk = { 22, 0, 0 },
		waist = { -6, 0, 0 },
		neck = { 18, 25, 0 },
		shoulderR = { 128, 0, 14 },
		elbowR = 55,
		shoulderL = { 122, 0, -14 },
		elbowL = 60,
		hipR = { 28, 0, 6 },
		kneeR = 40,
		hipL = { -10, 0, -6 },
		kneeL = 20,
		r6_pelvis = { 0, 1.98, 0.45 },
	}),
	SmokerDrag = table.freeze({
		anchor = "root",
		mask = "full",
		face = "partner",
		pelvis = { 0, 1.75, 0.46 },
		trunk = { -25, 0, 0 },
		waist = { -6, 0, 0 },
		neck = { -14, 0, 0 },
		shoulderR = { -8, 30, -4 },
		elbowR = 80,
		shoulderL = { -8, -30, 4 },
		elbowL = 80,
		hipR = { -24, 0, 4 },
		kneeR = 58,
		hipL = { -8, 0, -4 },
		kneeL = 34,
	}),
	SmokerHold = table.freeze({
		anchor = "root",
		mask = "full",
		face = "partner",
		pelvis = { 0, 2.12, 0.12 },
		trunk = { 6, 0, 0 },
		waist = { 10, 0, 0 },
		neck = { 30, 0, 8 },
		shoulderR = { -4, 30, -6 },
		elbowR = 100,
		shoulderL = { -4, -30, 6 },
		elbowL = 100,
		hipR = { 12, 0, 4 },
		kneeR = 26,
		ankleR = { -35, 0, 0 },
		hipL = { -6, 0, -4 },
		kneeL = 14,
		ankleL = { -35, 0, 0 },
	}),
	ChargerCarry = table.freeze({
		anchor = "carry",
		mask = "full",
		face = "partner",
		pelvis = { 0, 0, 0 },
		trunk = { -28, 0, 0 },
		waist = { -30, 0, 0 },
		neck = { 28, 0, 0 },
		shoulderR = { 120, 0, 30 },
		elbowR = 40,
		shoulderL = { 60, 0, -40 },
		elbowL = 70,
		hipR = { 48, 0, 6 },
		kneeR = 50,
		hipL = { 22, 0, -6 },
		kneeL = 20,
	}),
	ChargerPummel = table.freeze({
		anchor = "floor",
		mask = "full",
		face = "partner",
		pelvis = { 0, 0.6, -0.4 },
		trunk = { 84, 0, 0 },
		waist = { 0, 0, 0 },
		neck = { -10, 0, 0 },
		shoulderR = { 150, 0, 36 },
		elbowR = 30,
		shoulderL = { 160, 0, -28 },
		elbowL = 20,
		hipR = { 70, 0, 8 },
		kneeR = 10,
		hipL = { 64, 0, -8 },
		kneeL = 14,
		r6_shoulderR = { 150, 0, 40 },
		r6_shoulderL = { 158, 0, -34 },
	}),
	JockeyRide = table.freeze({
		anchor = "root",
		mask = "upper",
		face = "root",
		waist = { -8, 0, 6 },
		neck = { -18, 0, 0 },
		shoulderR = { 152, 0, 22 },
		elbowR = 88,
		shoulderL = { 146, 0, -24 },
		elbowL = 92,
	}),
	--[[ The angles of a held arm ("hold": both, "holdR": the right) are never
	     played: they stand in for the weapon's own hold in the offline checks
	     and pictures (PoseRig.holdTurn has what the game does). The leg in
	     front is the right one and the left is folded under: the camera and
	     the gun of the player who slides lean away from it. An R6 leg is one
	     piece and cannot fold, so it trails flat behind instead. ]]
	Slide = table.freeze({
		anchor = "root",
		mask = "full",
		face = "travel",
		arms = "hold",
		pelvis = { 0, 0.78, 0.3 },
		trunk = { 50, 0, 0 },
		waist = { -22, 0, 0 },
		neck = { -26, 0, 0 },
		shoulderR = { 38, 0, -8 },
		elbowR = 78,
		shoulderL = { 62, 0, 28 },
		elbowL = 40,
		hipR = { 22, 0, 5 },
		kneeR = 6,
		ankleR = { 12, 0, 0 },
		hipL = { 22, 0, -38 },
		kneeL = 140,
		ankleL = { -80, 0, 0 },
		r6_hipR = { 33, 0, 4 },
		r6_kneeR = 0,
		r6_hipL = { -122, 0, -14 },
		r6_kneeL = 0,
	}),
	SlideOneHand = table.freeze({
		anchor = "root",
		mask = "full",
		face = "travel",
		arms = "holdR",
		pelvis = { 0, 0.78, 0.3 },
		trunk = { 50, 0, 0 },
		waist = { -22, 0, 0 },
		neck = { -26, 0, 0 },
		shoulderR = { 80, 0, 0 },
		elbowR = 10,
		shoulderL = { -30, 0, -48 },
		elbowL = 26,
		hipR = { 22, 0, 5 },
		kneeR = 6,
		ankleR = { 12, 0, 0 },
		hipL = { 22, 0, -38 },
		kneeL = 140,
		ankleL = { -80, 0, 0 },
		r6_hipR = { 33, 0, 4 },
		r6_kneeR = 0,
		r6_hipL = { -122, 0, -14 },
		r6_kneeL = 0,
	}),
	Struggle = table.freeze({
		anchor = "root",
		mask = "upper",
		face = "root",
		waist = { -8, 0, 0 },
		neck = { 0, 0, 0 },
		shoulderR = { 60, 0, 30 },
		elbowR = 50,
		shoulderL = { 60, 0, -30 },
		elbowL = 50,
	}),
	Corpse = table.freeze({
		anchor = "floor",
		mask = "full",
		face = "root",
		pelvis = { 0, 0.6, 0.3 },
		trunk = { 84, 0, 0 },
		neck = { -10, 0, 25 },
		shoulderR = { 20, 0, 35 },
		elbowR = 20,
		shoulderL = { -10, 0, -40 },
		elbowL = 15,
		hipR = { 20, 0, 4 },
		kneeR = 30,
		hipL = { 10, 0, -4 },
		kneeL = 5,
	}),
	Buckle = table.freeze({
		anchor = "root",
		mask = "full",
		face = "root",
		pelvis = { 0, 1.45, 0.15 },
		trunk = { 16, 0, 0 },
		neck = { -10, 0, 0 },
		shoulderR = { 30, 0, 40 },
		elbowR = 20,
		shoulderL = { 30, 0, -40 },
		elbowL = 20,
		hipR = { 55, 0, 4 },
		kneeR = 95,
		hipL = { 45, 0, -4 },
		kneeL = 85,
		r6_pelvis = { 0, 1.74, 0.15 },
	}),
	Kneel = table.freeze({
		anchor = "root",
		mask = "full",
		face = "root",
		pelvis = { 0, 1.26, 0.2 },
		trunk = { -14, 0, 0 },
		neck = { 10, 0, 0 },
		shoulderR = { 30, 0, 10 },
		elbowR = 40,
		shoulderL = { 20, 0, -10 },
		elbowL = 30,
		hipR = { 88, 0, 4 },
		kneeR = 92,
		hipL = { -2, 0, -4 },
		kneeL = 95,
		ankleL = { -30, 0, 0 },
		r6_pelvis = { 0, 1.73, 0.2 },
	}),
	--[[ A medkit on oneself: down on one knee where a body stands still, and the same
	     arms bent over in a walk, whose legs are the avatar's own. The left forearm is
	     held across the chest and the right hand goes round it (SurvivorPoseSelect's
	     buildHeal). And one on a friend, both hands out to them. ]]
	HealKneel = table.freeze({
		anchor = "root",
		mask = "full",
		face = "root",
		pelvis = { 0, 1.26, 0.2 },
		trunk = { -10, 0, 0 },
		waist = { -14, 0, 0 },
		neck = { -16, 8, 0 },
		shoulderR = { 45, 92, 16 },
		elbowR = 80,
		shoulderL = { 26, -82, 3 },
		elbowL = 88,
		hipR = { 88, 0, 4 },
		kneeR = 92,
		hipL = { -2, 0, -4 },
		kneeL = 95,
		ankleL = { -30, 0, 0 },
		r6_pelvis = { 0, 1.73, 0.2 },
		r6_shoulderR = { 64, 0, -58 },
		r6_elbowR = 24,
		r6_shoulderL = { 50, 0, 42 },
		r6_elbowL = 0,
	}),
	HealStand = table.freeze({
		anchor = "root",
		mask = "upper",
		face = "root",
		waist = { -16, 0, 0 },
		neck = { -16, 8, 0 },
		shoulderR = { 45, 92, 16 },
		elbowR = 80,
		shoulderL = { 26, -82, 3 },
		elbowL = 88,
		r6_shoulderR = { 64, 0, -58 },
		r6_elbowR = 24,
		r6_shoulderL = { 50, 0, 42 },
		r6_elbowL = 0,
	}),
	HealFriend = table.freeze({
		anchor = "root",
		mask = "upper",
		face = "root",
		waist = { -14, 0, 0 },
		neck = { -6, 0, 0 },
		shoulderR = { 60, 16, -14 },
		elbowR = 34,
		shoulderL = { 64, -14, 16 },
		elbowL = 28,
	}),
	KneeOnLip = table.freeze({
		anchor = "root",
		mask = "full",
		face = "root",
		pelvis = { 0, 1.5, 0.1 },
		trunk = { -22, 0, 0 },
		neck = { 12, 0, 0 },
		shoulderR = { 45, 0, 12 },
		elbowR = 35,
		shoulderL = { 40, 0, -12 },
		elbowL = 35,
		hipR = { 70, 0, 5 },
		kneeR = 95,
		hipL = { 8, 0, -5 },
		kneeL = 55,
		r6_pelvis = { 0, 1.76, 0.1 },
	}),
})

SurvivorPoseConfig.Motion = table.freeze({
	Downed = table.freeze({
		{ "trunk", 1, 1.5, 0.33, 0, 0 },
		{ "shoulderR", 1, 1.2, 0.23, 0, 0 },
		{ "shoulderR", 2, 1, 0.31, 0, 0 },
		{ "hipR", 3, 4, 0.12, 0, 0 },
	}),
	Ledge = table.freeze({
		{ "hipR", 1, 18, 1.25, 0, 0 },
		{ "hipL", 1, 18, 1.25, 3.1416, 0 },
		{ "hipR", 3, 4, 1.25, 0.7, 0 },
		{ "hipL", 3, -4, 1.25, 0.7, 0 },
		{ "kneeR", 1, 22, 1.25, 1.5708, 2 },
		{ "kneeL", 1, 22, 1.25, 4.7124, 2 },
		{ "trunk", 2, 3, 0.31, 0, 0 },
		{ "trunk", 3, 2.5, 0.45, 0, 0 },
	}),
	LedgeLate = table.freeze({
		{ "hipR", 1, 22, 1.7, 0, 0 },
		{ "hipL", 1, 22, 1.7, 3.1416, 0 },
		{ "hipR", 3, 4, 1.7, 0.7, 0 },
		{ "hipL", 3, -4, 1.7, 0.7, 0 },
		{ "kneeR", 1, 22, 1.7, 1.5708, 2 },
		{ "kneeL", 1, 22, 1.7, 4.7124, 2 },
		{ "trunk", 2, 3, 0.31, 0, 0 },
		{ "trunk", 3, 2.5, 0.45, 0, 0 },
		{ "shoulderL", 1, 35, 1.6, 0, 0 },
		{ "elbowL", 1, 30, 1.6, 1, 0 },
	}),
	HealKneel = table.freeze({
		{ "shoulderR", 1, 18, 1.95, 0.876, 0 },
		{ "shoulderR", 2, 14, 1.95, 4.7124, 0 },
		{ "elbowR", 1, 20, 1.95, 2.11, 0 },
		{ "shoulderL", 1, 3, 1.95, 0, 0 },
		{ "neck", 1, 2, 0.4, 0, 0 },
	}),
	HealStand = table.freeze({
		{ "shoulderR", 1, 18, 1.95, 0.876, 0 },
		{ "shoulderR", 2, 14, 1.95, 4.7124, 0 },
		{ "elbowR", 1, 20, 1.95, 2.11, 0 },
		{ "shoulderL", 1, 3, 1.95, 0, 0 },
		{ "neck", 1, 2, 0.4, 0, 0 },
	}),
	HealFriend = table.freeze({
		{ "shoulderR", 1, 12, 1.95, 0, 0 },
		{ "shoulderR", 2, 14, 1.95, 1.5708, 0 },
		{ "elbowR", 1, 14, 1.95, 1.5708, 0 },
		{ "shoulderL", 1, 3, 1.95, 3.1416, 0 },
	}),
	HunterPin = table.freeze({
		{ "shoulderR", 1, 10, 1.82, 0, 0 },
		{ "shoulderL", 1, 10, 1.82, 3.1416, 0 },
		{ "elbowR", 1, 15, 1.82, 0, 0 },
		{ "elbowL", 1, 15, 1.82, 3.1416, 0 },
		{ "hipR", 1, 20, 1.11, 0, 1 },
		{ "kneeR", 1, 35, 1.11, 0, 1 },
		{ "hipL", 1, 20, 1.11, 3.1416, 1 },
		{ "kneeL", 1, 35, 1.11, 3.1416, 1 },
		{ "neck", 2, 8, 0.77, 0, 0 },
	}),
	HunterFend = table.freeze({
		{ "shoulderR", 1, 8, 1.8, 0, 0 },
		{ "shoulderL", 1, 8, 1.8, 3.1416, 0 },
		{ "trunk", 2, 6, 0.9, 0, 0 },
	}),
	SmokerDrag = table.freeze({
		{ "hipR", 1, 15, 2.2, 0, 0 },
		{ "hipL", 1, 15, 2.2, 3.1416, 0 },
		{ "trunk", 1, 1.5, 6, 0, 0 },
		{ "neck", 1, 8, 1.1, 0, 0 },
	}),
	SmokerHold = table.freeze({
		{ "trunk", 2, 12, 0.9, 0, 0 },
		{ "hipR", 1, 14, 1.6, 0, 0 },
		{ "hipL", 1, 14, 1.6, 3.1416, 0 },
		{ "neck", 3, 10, 0.5, 0, 0 },
		{ "elbowR", 1, 10, 1.67, 0, 0 },
		{ "elbowL", 1, 10, 1.67, 3.1416, 0 },
	}),
	ChargerCarry = table.freeze({
		{ "shoulderR", 1, 25, 2.4, 0, 0 },
		{ "shoulderL", 1, 25, 2.4, 3.1416, 0 },
		{ "hipR", 1, 20, 2, 0, 0 },
		{ "hipL", 1, 20, 2, 3.1416, 0 },
		{ "neck", 2, 15, 1.3, 0, 0 },
	}),
	ChargerPummel = table.freeze({
		{ "neck", 2, 20, 0.6, 0, 0 },
		{ "hipR", 1, 10, 0.8, 0, 0 },
		{ "hipL", 1, 10, 0.8, 3.1416, 0 },
	}),
	JockeyRide = table.freeze({
		{ "shoulderR", 1, 14, 2, 0, 0 },
		{ "shoulderL", 1, 14, 2, 3.1416, 0 },
		{ "elbowR", 1, 15, 2, 0.5, 0 },
		{ "elbowL", 1, 15, 2, 3.6416, 0 },
		{ "waist", 3, 7, 1.1, 0, 0 },
		{ "neck", 2, 12, 1.7, 0, 0 },
	}),
	Slide = table.freeze({
		{ "trunk", 1, 1.2, 5.3, 0, 0 },
		{ "neck", 1, 1, 5.3, 1.2, 0 },
		{ "hipR", 1, 1.5, 7.1, 0.6, 0 },
	}),
	SlideOneHand = table.freeze({
		{ "trunk", 1, 1.2, 5.3, 0, 0 },
		{ "neck", 1, 1, 5.3, 1.2, 0 },
		{ "hipR", 1, 1.5, 7.1, 0.6, 0 },
	}),
	Struggle = table.freeze({
		{ "shoulderR", 1, 25, 2, 0, 0 },
		{ "shoulderL", 1, 25, 2, 3.1416, 0 },
		{ "neck", 2, 15, 1.5, 0, 0 },
	}),
})

--[[ standHeight per the Humanoid docs: R15 HipHeight + RootPart.Size.Y/2, R6 the left leg's height + RootPart.Size.Y/2
     + HipHeight (Cutscene.lua:271-280 uses 2 for the R6 leg). Pose translations scale with standHeight / 3. ]]
function SurvivorPoseConfig.standHeight(character: Model): number
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not humanoid or not root then
		return 3
	end
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		local leg = character:FindFirstChild("Left Leg")
		local legHeight = if leg and leg:IsA("BasePart") then leg.Size.Y else 2
		return math.max(legHeight + root.Size.Y / 2 + humanoid.HipHeight, 1)
	end
	return math.max(humanoid.HipHeight + root.Size.Y / 2, 1)
end

--[[ Where a pinning Hunter's root goes for the floor pin (Hunter.lua stepPin, PoseLineup, pose_previz.py): over
     the lying survivor's chest, behind their root, facing their head, pitched forward. victim is the victim's root
     CFrame, floorY the floor under it, scale the victim's standHeight / 3. ]]
function SurvivorPoseConfig.hunterSeat(victim: CFrame, floorY: number, scale: number): CFrame
	local pin = SurvivorPoseConfig.Hunter
	local look = victim.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	local back = if flat.Magnitude > 1e-3 then -flat.Unit else Vector3.zAxis
	local position = victim.Position
	local seat = Vector3.new(position.X, floorY + pin.Height * scale, position.Z) + back * (pin.Back * scale)
	return CFrame.lookAt(seat, seat + back) * CFrame.Angles(-math.rad(pin.Pitch), 0, 0)
end

return SurvivorPoseConfig
