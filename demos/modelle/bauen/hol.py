"""Holt die Modelle von Poly Haven (CC0) in 1k nach ph/. Danach: python3 modelle.py ph ..  und  python3 boden.py .."""
import json,urllib.request,os,sys,concurrent.futures as cf
base=os.path.dirname(os.path.abspath(__file__))+'/ph/'
ids='''portable_generator hand_truck vintage_suitcase wooden_crate_02 wooden_barrels_01 old_military_crate wooden_ladder metal_jerrycan korean_public_payphone_01 utility_box_01 street_lamp_01 Lantern_01 wooden_lantern_01 standing_chalkboard_01 painted_wooden_bench WetFloorSign_01 concrete_road_barrier
stone_fire_pit plastic_monobloc_chair_01 Ukulele_01 boombox sofa_02 barrel_stove old_tyre wooden_picnic_table wine_bottles_01 can_rusted hamburger_buns bananas strawberry_chocolate_cake cardboard_box_01 plastic_crate_02 brass_pan_01 propane_tank metal_trash_can trashbag CashRegister_01 CoffeeCart_01
tree_stump_01 tree_stump_02 dead_tree_trunk rock_moss_set_01 boulder_01 fern_02 shrub_03 shrub_sorrel_01 nettle_plant weed_plant_02 dry_branches_medium_01 bark_debris_01 pine_roots
modular_wooden_pier lifebuoy rubber_duck_toy wooden_bucket_01 rubber_boots garden_gnome concrete_cat_statue horse_statue_01 covered_car wheelchair_01 Megaphone_01 treasure_chest street_rat dirty_football sledgehammer_01 Television_01 old_gas_mask cannon_01 lion_head BarberShopChair_01 planter_box_01 ship_pinnace wooden_table_02 wooden_axe fishermans_hat croissant fire_hydrant sofa_03 gothic_statue wooden_stool_01 marble_bust_01 baseball_bat'''.split()
def get(u):
    return urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'curl/8.5'}),timeout=100).read()
def one(m):
    p=base+m
    if os.path.exists(p+'/ok'): return m+' da'
    try:
        d=json.loads(get('https://api.polyhaven.com/files/'+m))
        g=d['gltf']['1k']['gltf']
        tot=sum(v['size'] for v in g['include'].values())
        if tot>60e6: return f'{m} ZU GROSS {tot/1e6:.0f}'
        os.makedirs(p+'/textures',exist_ok=True)
        open(p+'/m.gltf','wb').write(get(g['url']))
        for k,v in g['include'].items(): open(p+'/'+k,'wb').write(get(v['url']))
        for k in d:
            if 'alpha' in k.lower():
                r=d[k].get('1k',{}); f=r.get('png') or r.get('jpg')
                if f: open(p+'/textures/ALPHA_'+k+'.'+f['url'].rsplit('.',1)[1],'wb').write(get(f['url']))
        open(p+'/ok','w').write('')
        return f'{m} {tot/1e6:.1f}'
    except Exception as e: return f'{m} FEHLER {e}'
with cf.ThreadPoolExecutor(8) as x: print('; '.join(x.map(one,ids)))
