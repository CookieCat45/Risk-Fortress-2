#pragma semicolon 1
#pragma newdecls required

enum struct VScriptCmd
{
    // SP2 permits at most 4096 bytes in each flat enum-struct field.
    char CodeFirst[4096];
    char CodeRest[4096];

    void GetCode(char[] buffer, int size)
    {
        int i;
        while (i < sizeof(this.CodeFirst) && i < size - 1)
        {
            buffer[i] = this.CodeFirst[i];
            if (!buffer[i])
                return;
            i++;
        }
        if (i == sizeof(this.CodeFirst))
            strcopy(buffer[i], size - i, this.CodeRest);
        else
            buffer[i] = 0;
    }
    void Append(const char[] str)
    {
        static char code[8192];
        this.GetCode(code, sizeof(code));
        StrCat(code, sizeof(code), str);
        for (int i; i < sizeof(this.CodeFirst); i++)
        {
            this.CodeFirst[i] = code[i];
            if (!code[i])
            {
                this.CodeRest[0] = 0;
                return;
            }
        }
        strcopy(this.CodeRest, sizeof(this.CodeRest), code[4096]);
    }
    
    void Clear()
    {
        this.CodeFirst[0] = 0;
        this.CodeRest[0] = 0;
    }
    
    void Run(int entity)
    {
        static char code[8192];
        this.GetCode(code, sizeof(code));
        static char str[8192];
        FormatEx(str, sizeof(str), "if(self!=null && self.IsValid())%s", code);
        RunScriptCode(entity, str);
    }
    
    int Run_ReturnInt(int entity)
    {
        static char code[8192];
        this.GetCode(code, sizeof(code));
        static char str[8192];
        FormatEx(str, sizeof(str), "if(self!=null && self.IsValid())NetProps.SetPropString(activator, `m_iszMessage`, %s.tostring())", code);
        return RunScriptCode_ReturnInt(entity, str);
    }
    
    float Run_ReturnFloat(int entity)
    {
        static char code[8192];
        this.GetCode(code, sizeof(code));
        static char str[8192];
        FormatEx(str, sizeof(str), "if(self!=null && self.IsValid())NetProps.SetPropString(activator, `m_iszMessage`, %s.tostring())", code);
        return RunScriptCode_ReturnFloat(entity, str);
    }
    
    int Run_ReturnString(int entity, char[] buffer, int size)
    {
        static char code[8192];
        this.GetCode(code, sizeof(code));
        static char str[8192];
        FormatEx(str, sizeof(str), "if(self!=null && self.IsValid())NetProps.SetPropString(activator, `m_iszMessage`, %s.tostring())", code);
        return RunScriptCode_ReturnString(entity, str, buffer, size);
    }
    
    void Run_ReturnVector(int entity, float buffer[3])
    {
        static char code[8192];
        this.GetCode(code, sizeof(code));
        static char str[8192];
        FormatEx(str, sizeof(str), "if(self!=null && self.IsValid())NetProps.SetPropString(activator, `m_iszMessage`, %s.tostring())", code);
        RunScriptCode_ReturnVector(entity, str, buffer);
    }
}

void RunScriptCode(int entity, const char[] code)
{
	SetVariantString(code);
	AcceptEntityInput(entity, "RunScriptCode");
}

static int g_iScriptSlave = INVALID_ENT;
// Set the m_iszMessage property of "activator" in the script code to the return value
int RunScriptCode_ReturnInt(int entity, const char[] code)
{
	if (EntRefToEntIndex(g_iScriptSlave) == INVALID_ENT)
	{
		g_iScriptSlave = EntIndexToEntRef(CreateEntityByName("game_text"));
	}
	
	SetVariantString(code);
	AcceptEntityInput(entity, "RunScriptCode", g_iScriptSlave);
	static char name[128];
	GetEntPropString(g_iScriptSlave, Prop_Data, "m_iszMessage", name, sizeof(name));
	return StringToInt(name);
}

// Set the m_iszMessage property of "activator" in the script code to the return value
float RunScriptCode_ReturnFloat(int entity, const char[] code)
{
	if (EntRefToEntIndex(g_iScriptSlave) == INVALID_ENT)
	{
		g_iScriptSlave = EntIndexToEntRef(CreateEntityByName("game_text"));
	}
	
	SetVariantString(code);
	AcceptEntityInput(entity, "RunScriptCode", g_iScriptSlave);
	static char name[128];
	GetEntPropString(g_iScriptSlave, Prop_Data, "m_iszMessage", name, sizeof(name));
	return StringToFloat(name);
}

// Set the m_iszMessage property of "activator" in the script code to the return value
int RunScriptCode_ReturnString(int entity, const char[] code, char[] buffer, int size)
{
	if (EntRefToEntIndex(g_iScriptSlave) == INVALID_ENT)
	{
		g_iScriptSlave = EntIndexToEntRef(CreateEntityByName("game_text"));
	}
	
	SetVariantString(code);
	AcceptEntityInput(entity, "RunScriptCode", g_iScriptSlave);
	static char name[128];
	GetEntPropString(g_iScriptSlave, Prop_Data, "m_iszMessage", name, sizeof(name));
	return strcopy(buffer, size, name);
}

// Set the m_iszMessage property of "activator" in the script code to the return value
void RunScriptCode_ReturnVector(int entity, const char[] code, float buffer[3])
{
	if (EntRefToEntIndex(g_iScriptSlave) == INVALID_ENT)
	{
		g_iScriptSlave = EntIndexToEntRef(CreateEntityByName("game_text"));
	}
	
	SetVariantString(code);
	AcceptEntityInput(entity, "RunScriptCode", g_iScriptSlave);
	static char name[128];
	GetEntPropString(g_iScriptSlave, Prop_Data, "m_iszMessage", name, sizeof(name));
	ReplaceString(name, sizeof(name), "(vector : (", "", false);
	ReplaceString(name, sizeof(name), ")", "", false);
	char buffers[3][32];
	int count = ExplodeString(name, ", ", buffers, sizeof(buffers), sizeof(buffers[]), true);
	for (int i = 0; i < count; i++)
	{
		buffer[i] = StringToFloat(buffers[i]);
	}
}
