# Survey extracts for the Hong Kong events

Source: [Hong Kong SAR Government, CSDI Portal](https://portal.csdi.gov.hk/csdi-webpage/doc/TNC). Intellectual property in the original data remains with the HKSAR Government and the relevant organisations, including the Transport Department, Lands Department, Highways Department and Civil Engineering and Development Department. The game modifies geometry and is not an official event or driving guide.

See the [survey and route selection](../../../docs/specs/hong-kong/README.md), [urban observations](../../../docs/specs/hong-kong/HARBOUR_FIELD.md), [ridge observations](../../../docs/specs/hong-kong/TWISK_FIELD.md) and [attributions](../../../web/CREDITS.txt). Distances in the CSV tables are stations along the source Transport Department links, before connecting and resampling for racing. E/N use EPSG:2326. Heights are metres above Hong Kong Principal Datum. Measurements are a mix of mapped boundaries, bare earth elevation, heights cut through the untextured 3D meshes, and interpolations. The closed-course plan documents the limits of these data.

## R40

The Highways Department's [register](https://portal.csdi.gov.hk/csdi-webpage/dataset/hyd_rcd_1632210213867_60179) is available through the Hong Kong SAR Government's [CSDI Portal](https://portal.csdi.gov.hk/csdi-webpage/doc/TNC). The original data belongs to the Government and the relevant organisations. This independent game is neither endorsed by them nor suitable for navigation or engineering.

`hyd_tree_register.csv` retains six survey attributes for 3,481 records on ROUTE TWISK within 18 m of the surveyed centreline. XY is EPSG:2326. HEIGHT, SPREAD and TR_LEVEL are in metres, with 77 levels absent. The register covers managed trees only. The offline compiler selects compatible roots and dimensions. See [the selection and lighting criteria](../../../docs/specs/hong-kong/TWISK_VERGES.md) and [the extraction script](../twisk/reduce_trees.py) for the exact query, raw page fingerprints and cut. This directory is excluded from the game's import process.
