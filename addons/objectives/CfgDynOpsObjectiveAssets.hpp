// What a "destroy" objective may spawn, by the faction class that owns the
// asset. A faction without an entry uses its side's (EAST, GUER). Classes that
// are not loaded are skipped, so entries may name DLC or mod content. Add
// entries (in this class, from your own addon's config) for other factions.
class CfgDynOpsObjectiveAssets {
    // CSAT (Pacific): weapons cache, ammo truck, device truck, AA vehicle.
    OPF_T_F[] = {"Box_T_East_Ammo_F", "O_T_Truck_03_ammo_ghex_F", "O_T_Truck_03_device_ghex_F", "O_T_APC_Tracked_02_AA_ghex_F"};
    // Syndikat: weapons caches, armed jeep, truck.
    IND_C_F[] = {"Box_Syndicate_Ammo_F", "Box_Syndicate_WpsLaunch_F", "I_C_Offroad_02_LMG_F", "I_C_Van_01_transport_F"};

    EAST[] = {"Box_East_AmmoVeh_F", "O_Truck_03_ammo_F", "O_Truck_03_device_F", "O_APC_Tracked_02_AA_F"};
    GUER[] = {"Box_IND_AmmoVeh_F", "I_Truck_02_ammo_F", "I_APC_Wheeled_03_cannon_F"};
};
