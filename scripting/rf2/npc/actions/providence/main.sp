#pragma semicolon 1
#pragma newdecls required

static NextBotActionFactory g_ActionFactory;

methodmap RF2_ProvidenceMainAction < NextBotAction
{
	public RF2_ProvidenceMainAction()
	{
		return view_as<RF2_ProvidenceMainAction>(g_ActionFactory.Create());
	}

	public static NextBotActionFactory GetFactory()
	{
		if (!g_ActionFactory)
		{
			g_ActionFactory = new NextBotActionFactory("RF2_ProvidenceMainAction");
			g_ActionFactory.SetCallback(NextBotActionCallbackType_Update, Update);
            g_ActionFactory.SetEventCallback(EventResponderType_OnCommandString, OnCommandString);
		}
		
		return g_ActionFactory;
	}
}

static int Update(RF2_ProvidenceMainAction action, RF2_Providence boss, float interval)
{
    boss.DetermineSequence();
    if (boss.Phase == ProvidencePhase_Intro)
    {
        // don't do anything yet
        return action.Continue();
    }

	if (!boss.IsTargetValid() || GetGameTime() >= boss.SwitchTargetTime)
	{
		boss.GetNewTarget(TargetMethod_ClosestNew, TargetType_NoMinions);
        boss.SwitchTargetTime = GetGameTime() + 12.0;
	}
    
    if (boss.IsTargetValid())
    {
        if (GetGameTime() >= boss.NextAttackTime && IsLOSClear(boss.index, boss.Target))
        {
            float dist = DistBetween(boss.index, boss.Target);
            const float requiredDist = 1750.0;
            if (dist <= requiredDist)
            {
                boss.Locomotion.Stop();
                ArrayList allowedAttacks = new ArrayList();
                allowedAttacks.Push(ProvidenceAttack_Projectile);
                allowedAttacks.Push(ProvidenceAttack_ExplosiveSlash);
                if (boss.CanDoSpinAttack())
                {
                    allowedAttacks.Clear(); // Always use spin when available
                    allowedAttacks.Push(ProvidenceAttack_SpinDash);
                }
                else if (boss.CanDoGroundStabAttack())
                {
                    allowedAttacks.Push(ProvidenceAttack_Shockwave);
                }

                boss.NextAttackTime = GetGameTime()+GetRandomFloat(1.25, 1.75); // attacks should add to this value automatically based on their length
                int attack = allowedAttacks.Get(GetRandomInt(0, allowedAttacks.Length-1));
                delete allowedAttacks;
                boss.SetPropFloat(Prop_Send, "m_flPlaybackRate", 1.0);
                bool closeEnough = true;
                if (attack != ProvidenceAttack_SpinDash)
                {
                    // other attacks need to start closer to the target if we're fast enough
                    closeEnough = dist <= fmax(900.0, requiredDist * (boss.BaseSpeed/boss.BaseNpc.flRunSpeed));
                }
                
                if (closeEnough)
                {
                    switch (attack)
                    {
                        case ProvidenceAttack_Shockwave: return action.SuspendFor(RF2_ProvidenceShockwaveAttack(), "Create a huge shockwave");
                        case ProvidenceAttack_Projectile: return action.SuspendFor(RF2_ProvidenceProjectileAttack(), "Shooting fireballs");
                        case ProvidenceAttack_ExplosiveSlash: return action.SuspendFor(RF2_ProvidenceExplosiveSlashAttack(), "Kaboom!");
                        case ProvidenceAttack_SpinDash: return action.SuspendFor(RF2_ProvidenceSpinDashAttack(), "Spin to win");
                    }
                }
            }
            else
            {
                // Move closer until we're in range
                boss.ApproachEntity(boss.Target);
            }
        }
        else
        {
            boss.ApproachEntity(boss.Target);
        }
    }
    else if (boss.Locomotion.IsRunning())
    {
        boss.Locomotion.Stop();
    }
    
    if (boss.Phase == ProvidencePhase_Solo || boss.Phase == ProvidencePhase_Crystals)
    {
        // Increase Providence's move speed as time passes - this is intended to punish players that take too long to kill him
        static float updateTime;
        if (updateTime <= GetTickedTime())
        {
            float cap;
            switch (g_iDifficultyLevel)
            {
                case DIFFICULTY_SCRAP: cap = 0.0;
                case DIFFICULTY_IRON: cap = 50.0;
                case DIFFICULTY_STEEL: cap = 150.0;
                case DIFFICULTY_TITANIUM, DIFFICULTY_AUSTRALIUM: cap = 250.0;
            }
            
            float speedIncrease = 0.15;
            boss.SpeedBonus = fmin(cap, boss.SpeedBonus+speedIncrease);
            boss.BaseNpc.flRunSpeed = boss.BaseSpeed + boss.SpeedBonus;
            float playbackRate = (boss.BaseNpc.flRunSpeed / boss.BaseSpeed) * 0.85;
            playbackRate = fmax(1.0, fmin(playbackRate, 1.75));
            boss.SetPropFloat(Prop_Send, "m_flPlaybackRate", playbackRate);
            //DebugMsgNoSpam("Providence's Speed: %.2f", boss.BaseNpc.flRunSpeed);
            updateTime = GetTickedTime()+0.1;
        }
    }

	return action.Continue();
}

static int OnCommandString(RF2_ProvidenceMainAction action, RF2_Providence boss, const char[] command)
{
    if (strcmp2(command, "endintro") && boss.Phase == ProvidencePhase_Intro)
    {
        EmitSoundToAll(SND_LASTMAN);
        boss.Phase = ProvidencePhase_Solo;
        boss.NextAttackTime = GetGameTime()+3.5;
        boss.HealthText = CreateHealthText(boss.index, 230.0, 35.0, "FALSE PROVIDENCE");
	    boss.HealthText.SetHealthColor(HEALTHCOLOR_HIGH, {65, 0, 100, 255});
        boss.SetGlow(true);
        boss.SetGlowColor(120, 0, 120, 255);
        
        // Hotfix
        for (int i = 1; i <= MaxClients; i++)
        {
            if (IsClientInGame(i) && IsPlayerAlive(i) && GetClientTeam(i) == TEAM_ENEMY)
            {
                SilentlyKillPlayer(i);
            }
        }
    }
    else if (strcmp2(command, "retreat_phase") && boss.Phase == ProvidencePhase_Solo)
    {
        // Retreat into second phase
        boss.RemoveAllGestures();
        return action.TryChangeTo(RF2_ProvidenceRetreatAction(), RESULT_CRITICAL, "Retreating because I'm damaged badly");
    }
    else if (strcmp2(command, "death") && boss.Phase == ProvidencePhase_Crystals)
    {
        boss.RemoveAllGestures();
        return action.TryChangeTo(RF2_ProvidenceDeathAction(), RESULT_CRITICAL, "I'm dead");
    }

    return action.TryContinue();
}
