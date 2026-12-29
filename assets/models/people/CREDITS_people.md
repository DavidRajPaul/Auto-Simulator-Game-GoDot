# People (made by tools/assets/process_people.py)

| File | Source | Licence |
|---|---|---|
| `assets/models/people/old_man_veshti.glb` | indian_old_man_walking | "Indian Old man walking" by anandmohan662 (Sketchfab), CC BY 4.0 |
| `assets/models/people/young_man.glb` | alex_texel_a-pose | "Alex Texel A-pose" by alex.texelsales (Sketchfab), CC BY 4.0 |
| `assets/models/people/woman_saree_violet.glb` | female_test | "Female test" by CloudHubOmniTeam (Sketchfab), CC BY 4.0 |
| `assets/models/people/woman_saree_green.glb` | female_test | "Female test" by CloudHubOmniTeam (Sketchfab), CC BY 4.0, saree recoloured |
| `assets/models/people/woman_saree_maroon.glb` | female_test | "Female test" by CloudHubOmniTeam (Sketchfab), CC BY 4.0, saree recoloured |
| `assets/models/people/man_casual.glb` | chennai_man_rpm | "Dhanush 3d model" by Peter Charles (Sketchfab), CC BY 4.0 — face repainted as a generic character |
| `assets/models/people/woman_saree_kanchi.glb` | wife_final | "Wife Final" by svgmishra95 (Sketchfab), CC BY 4.0 |
| `assets/models/people/woman_coat.glb` | lady_in_coat | "Lady in Coat" by aribb (Sketchfab), CC BY 4.0 |
| `assets/models/people/girl_churidar.glb` | south_indian_women | "South Indian Women" by alnmathew (Sketchfab), CC BY 4.0 |
| `assets/models/people/quest/meena.glb` | south_indian_women | Same character, churidar recoloured pink (`tools/assets/make_meena.py`); "South Indian Women" by alnmathew (Sketchfab), CC BY 4.0 |
| `assets/models/people/girl_pavadai.glb` | south_indian_women | "South Indian Women" by alnmathew (Sketchfab), CC BY 4.0 |
| `assets/models/people/mixamo_ch22.glb` | Mixamo "Ch22" (skinned Walk.fbx, owner-supplied) | Adobe Mixamo character, used under the Mixamo terms (royalty-free in games; raw FBX not redistributed) |
| `assets/models/people/quest/paati.glb` | old_chennai_woman_3d_model (owner-supplied, Nov 9) | Owner-generated with Tripo AI (rig with `sit` / `walk` clips); quest rider "Paati" in sq_004 |
| `assets/models/people/quest/musician.glb` | Chennai musician (owner-supplied, Nov 9) | Owner-generated with Tripo AI (rig with `sit` / `walk` clips); quest rider in sq_003 |
| `assets/models/people/quest/student.glb` | College student (owner-supplied, Nov 9) | Owner-generated with Tripo AI (rig with `sit` / `walk` clips); quest rider in sq_014 |
| `assets/models/people/quest/job_seeker.glb` | Job seeker (owner-supplied, Nov 9) | Owner-generated with Tripo AI (rig with `sit` / `walk` clips); quest rider in sq_021 |
| `assets/models/people/quest/puppy/scene.gltf` | "Dog Puppy" by kenchoo (Sketchfab) | CC-BY-4.0. This work is based on "Dog Puppy" (https://sketchfab.com/3d-models/dog-puppy-72331763040e4314b154f84348fe0957) by kenchoo (https://sketchfab.com/kenchoo) licensed under CC-BY-4.0 (http://creativecommons.org/licenses/by/4.0/). Quest rider in sq_009 (Kutty); licence in `puppy/license.txt`. No sit or walk clip yet: she stands on the bench and hops. |

Animation clips on every pedestrian GLB (`run`, `dodge`, `stumble`, `fallen`, `get_up`, `wave`, `talk`, `talk_2`, `talk_4`, `drink`, `flee_look`, `flee`): Adobe Mixamo animations downloaded by the owner and retargeted by `tools/assets/add_mixamo_clips.py`; used under the Mixamo terms (royalty-free in games; raw FBX files are not redistributed). `talk_2` / `talk_4` (Talking_2, Talking_4) were added Nov 14.

Nov 20: the saree, churidar and pavadai women were rebuilt with faces and hands kept at full detail (`tools/assets/people_detail.py`); their street clips were carried over from the previous GLBs by `tools/assets/copy_people_clips.py` (woman_saree_kanchi took Female test's, woman_coat took the removed woman_modern's).
| `assets/models/people/man_check_blue.glb` | police_src.glb (owner-supplied, Dec 28) | Owner-generated with Tripo AI; clothes and hair repainted (`tools/assets/add_police_people.py`) |
| `assets/models/people/man_elder_green.glb` | police_src.glb (owner-supplied, Dec 28) | Owner-generated with Tripo AI; clothes and hair repainted (`tools/assets/add_police_people.py`) |
| `assets/models/people/man_clean_maroon.glb` | police_src.glb (owner-supplied, Dec 28) | Owner-generated with Tripo AI; clothes and hair repainted (`tools/assets/add_police_people.py`) |
| `assets/models/people/woman_saree_mustard.glb` | sari_ladies (owner-supplied, Dec 29) | Owner-generated with Tripo AI; saree colours and small marks varied (`tools/assets/add_sari_ladies.py`) |
| `assets/models/people/woman_saree_teal.glb` | sari_ladies (owner-supplied, Dec 29) | Owner-generated with Tripo AI; saree colours and small marks varied (`tools/assets/add_sari_ladies.py`) |
| `assets/models/people/woman_saree_rose.glb` | sari_ladies (owner-supplied, Dec 29) | Owner-generated with Tripo AI; saree colours and small marks varied (`tools/assets/add_sari_ladies.py`) |
| `assets/models/people/woman_saree_violet_check.glb` | sari_ladies (owner-supplied, Dec 29) | Owner-generated with Tripo AI; saree colours and small marks varied (`tools/assets/add_sari_ladies.py`) |
| `assets/models/people/woman_saree_blue_check.glb` | sari_ladies (owner-supplied, Dec 29) | Owner-generated with Tripo AI; saree colours and small marks varied (`tools/assets/add_sari_ladies.py`) |
| `assets/models/people/woman_saree_red_check.glb` | sari_ladies (owner-supplied, Dec 29) | Owner-generated with Tripo AI; saree colours and small marks varied (`tools/assets/add_sari_ladies.py`) |
| `assets/models/people/casual_boy_mustard.glb` | casual children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; clothes, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/casual_boy_teal.glb` | casual children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; clothes, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/casual_boy_red.glb` | casual children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; clothes, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/casual_boy_blue.glb` | casual children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; clothes, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/casual_girl_yellow.glb` | casual children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; clothes, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/casual_girl_pink.glb` | casual children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; clothes, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/casual_girl_green.glb` | casual children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; clothes, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/casual_girl_sky.glb` | casual children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; clothes, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/school_boy_sky.glb` | school children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; uniform, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/school_boy_white.glb` | school children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; uniform, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/school_boy_cream.glb` | school children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; uniform, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/school_boy_yellow.glb` | school children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; uniform, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/school_girl_red.glb` | school children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; uniform, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/school_girl_green.glb` | school children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; uniform, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/school_girl_blue.glb` | school children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; uniform, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/people/school_girl_mustard.glb` | school children (owner-supplied, Dec 29) | Owner-generated with Tripo AI; uniform, small marks and proportions varied (`tools/assets/add_school_children.py`) |
| `assets/models/police/traffic_constable.glb` | police_src.glb (owner-supplied, Dec 28) | Owner-generated with Tripo AI |
