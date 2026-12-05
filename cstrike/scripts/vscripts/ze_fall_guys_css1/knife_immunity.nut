function CollectEventsInScope(events) {
    local events_id = UniqueString()
    getroottable()[events_id] <- events
    local events_table = getroottable()[events_id]
    local Instance = self
    foreach (name, callback in events) {
        local callback_binded = callback.bindenv(this) 
        events_table[name] = @(params) Instance.IsValid() ? callback_binded(params) : delete getroottable()[events_id]
    }
    __CollectGameEventCallbacks(events_table)    
}

::IsAllImmune <- false

CollectEventsInScope({
    OnScriptHook_OnTakeDamage = function(damage_table) {
        local entity = damage_table.const_entity
        local attacker = damage_table.attacker
        local entity_script = entity.GetScriptScope()
        
        if (IsAllImmune && entity.IsPlayer() && attacker.IsPlayer()) {
            damage_table.damage = 0
            damage_table.attacker = null
            damage_table.early_out = true
        }
    }
})