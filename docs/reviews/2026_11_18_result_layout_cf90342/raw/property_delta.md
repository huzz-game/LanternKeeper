# Planned property delta — NOT applied or engine validated

Frozen source: `cca4deefa219392ba9c75681fb4ea1a5775775ee`. Existing scene files are unchanged.
New nodes are static dispatcher declarations, not a runtime scene builder.

| Plan | Node | Property | Before | Planned after |
|---|---|---|---|---|
| layout_ops.json | Margin/Frame/Column/Body | theme_override_constants/separation | 28 | 0 |
| layout_ops.json | Margin/Frame/Column/Body/LeftPadding | [add node] | None | Control |
| layout_ops.json | Margin/Frame/Column/Body/ColumnGap | [add node] | None | Control |
| layout_ops.json | Margin/Frame/Column/Body/Left | size_flags_stretch_ratio | 1.12 | 1.1102941176470589 |
| layout_ops.json | Margin/Frame/Column/Body/Left/MapTitle | custom_minimum_size | Vector2(0, 37) | {"__type": "Vector2", "x": 0, "y": 29} |
| layout_ops.json | Margin/Frame/Column/Body/Left/MapTitle | theme_override_font_sizes/font_size | 25 | 1 |
| layout_ops.json | Margin/Frame/Column/Body/Left/MapFrame | custom_minimum_size | Vector2(0, 270) | {"__type": "Vector2", "x": 0, "y": 378} |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow | [add node] | None | HBoxContainer |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow/Balance | [add node] | None | Control |
| layout_ops.json | Margin/Frame/Column/Body/Left/Photo | [reparent] | Margin/Frame/Column/Body/Left/Photo | Margin/Frame/Column/Body/Left/PhotoRow/Photo |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoStatus | [reparent] | Margin/Frame/Column/Body/Left/PhotoStatus | Margin/Frame/Column/Body/Left/PhotoRow/PhotoStatus |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow/Photo | custom_minimum_size | Vector2(236, 42) | {"__type": "Vector2", "x": 236, "y": 47} |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow/Photo | size_flags_horizontal | 4 | 0 |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow/Photo | size_flags_vertical | <default or inherited> | 4 |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow/PhotoStatus | custom_minimum_size | Vector2(0, 24) | {"__type": "Vector2", "x": 0, "y": 40} |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow/PhotoStatus | size_flags_horizontal | <default or inherited> | 3 |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow/PhotoStatus | size_flags_vertical | <default or inherited> | 4 |
| layout_ops.json | Margin/Frame/Column/Body/Left/PhotoRow/PhotoStatus | focus_mode | 2 | 2 |
| layout_ops.json | Margin/Frame/Column/Body/Right/Arts | size_flags_horizontal | <default or inherited> | 4 |
| layout_ops.json | Margin/Frame/Column/Body/Right/Arts | theme_override_constants/separation | 18 | 6 |
| layout_ops.json | Margin/Frame/Column/Body/Right/Wicks | size_flags_horizontal | <default or inherited> | 4 |
| layout_ops.json | Margin/Frame/Column/Body/Right/Wicks | theme_override_constants/separation | 18 | 6 |
| layout_ops.json | Margin/Frame/Column/Body/Right/Arts/ArtOne | custom_minimum_size | <default or inherited> | {"__type": "Vector2", "x": 122, "y": 128} |
| layout_ops.json | Margin/Frame/Column/Body/Right/Arts/ArtTwo | custom_minimum_size | <default or inherited> | {"__type": "Vector2", "x": 122, "y": 128} |
| layout_ops.json | Margin/Frame/Column/Body/Right/Arts/ArtThree | custom_minimum_size | <default or inherited> | {"__type": "Vector2", "x": 122, "y": 128} |
| layout_ops.json | Margin/Frame/Column/Body/Right/Arts/ArtFour | custom_minimum_size | <default or inherited> | {"__type": "Vector2", "x": 122, "y": 128} |
| layout_ops.json | Margin/Frame/Column/Body/Right/Wicks/WickOne | custom_minimum_size | <default or inherited> | {"__type": "Vector2", "x": 124, "y": 126} |
| layout_ops.json | Margin/Frame/Column/Body/Right/Wicks/WickTwo | custom_minimum_size | <default or inherited> | {"__type": "Vector2", "x": 124, "y": 126} |
| layout_ops.json | Margin/Frame/Column/Body/Right/Wicks/WickThree | custom_minimum_size | <default or inherited> | {"__type": "Vector2", "x": 124, "y": 126} |
| layout_ops.json | Margin/Frame/Column/Body/Right/Wicks/WickFour | custom_minimum_size | <default or inherited> | {"__type": "Vector2", "x": 124, "y": 126} |
| layout_ops.json | Margin/Frame/Column/Body/Right/ArtsTitle | custom_minimum_size | Vector2(0, 30) | {"__type": "Vector2", "x": 0, "y": 22} |
| layout_ops.json | Margin/Frame/Column/Body/Right/ArtsTitle | theme_override_font_sizes/font_size | 20 | 1 |
| layout_ops.json | Margin/Frame/Column/Body/Right/ArtsTitle/Caption | offset_top | -4.5 | -0.5 |
| layout_ops.json | Margin/Frame/Column/Body/Right/ArtsTitle/Caption | offset_bottom | -4.5 | -0.5 |
| layout_ops.json | Margin/Frame/Column/Body/Right/ArtsTitle/LeftDivider | offset_top | -16.5 | -12.5 |
| layout_ops.json | Margin/Frame/Column/Body/Right/ArtsTitle/LeftDivider | offset_bottom | 7.5 | 11.5 |
| layout_ops.json | Margin/Frame/Column/Body/Right/ArtsTitle/RightDivider | offset_top | -16.5 | -12.5 |
| layout_ops.json | Margin/Frame/Column/Body/Right/ArtsTitle/RightDivider | offset_bottom | 7.5 | 11.5 |
| layout_ops.json | Margin/Frame/Column/Body/Right/WicksTitle | custom_minimum_size | Vector2(0, 30) | {"__type": "Vector2", "x": 0, "y": 29} |
| layout_ops.json | Margin/Frame/Column/Body/Right/WicksTitle | theme_override_font_sizes/font_size | 20 | 1 |
| layout_ops.json | Margin/Frame/Column/Body/Right/WicksTitle/Caption | offset_top | 8.5 | 5.0 |
| layout_ops.json | Margin/Frame/Column/Body/Right/WicksTitle/Caption | offset_bottom | 8.5 | 5.0 |
| layout_ops.json | Margin/Frame/Column/Body/Right/WicksTitle/LeftDivider | offset_top | -3.5 | -7.0 |
| layout_ops.json | Margin/Frame/Column/Body/Right/WicksTitle/LeftDivider | offset_bottom | 20.5 | 17.0 |
| layout_ops.json | Margin/Frame/Column/Body/Right/WicksTitle/RightDivider | offset_top | -3.5 | -7.0 |
| layout_ops.json | Margin/Frame/Column/Body/Right/WicksTitle/RightDivider | offset_bottom | 20.5 | 17.0 |
| layout_ops.json | Margin/Frame/Column/Body/Right/Detail | custom_minimum_size | Vector2(0, 24) | {"__type": "Vector2", "x": 0, "y": 21} |
| layout_ops.json | Margin/Frame/Column/Footer | custom_minimum_size | Vector2(0, 100) | {"__type": "Vector2", "x": 0, "y": 84} |
| layout_ops.json | Margin/Frame/Column/Footer/Layer | custom_minimum_size | Vector2(0, 100) | {"__type": "Vector2", "x": 0, "y": 84} |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/NoticeLayout | anchor_top | <default or inherited> | 1.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/NoticeLayout | anchor_bottom | 1.0 | 1.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/NoticeLayout | offset_top | 4.0 | -96.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/NoticeLayout | offset_bottom | 4.0 | 4.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/SavedLayout | anchor_top | <default or inherited> | 1.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/SavedLayout | anchor_bottom | 1.0 | 1.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/SavedLayout | offset_top | <default or inherited> | -100.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/SavedLayout | offset_bottom | <default or inherited> | 0.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/SavedDivider | anchor_top | <default or inherited> | 1.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/SavedDivider | anchor_bottom | <default or inherited> | 1.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/SavedDivider | offset_top | 13.0 | -87.0 |
| layout_ops.json | Margin/Frame/Column/Footer/Layer/SavedDivider | offset_bottom | 17.0 | -83.0 |
| layout_ops.json | Margin/Frame/Column/TitlePlate/Backdrop | grow_horizontal | <default or inherited> | 1 |
| layout_ops.json | Margin/Frame/Column/TitlePlate/Backdrop | grow_vertical | <default or inherited> | 1 |
| map_aspect_ops.json | SubViewport | size | Vector2i(896, 480) | {"__type": "Vector2i", "x": 776, "y": 480} |
| map_aspect_ops.json | SubViewport/TerrainContext | position | Vector2(448, 240) | {"__type": "Vector2", "x": 388, "y": 240} |
| map_aspect_ops.json | SubViewport/BloomField | position | Vector2(448, 240) | {"__type": "Vector2", "x": 388, "y": 240} |
| map_aspect_ops.json | SubViewport/MeadowScenery | position | Vector2(448, 240) | {"__type": "Vector2", "x": 388, "y": 240} |
