$modelname "vetes/banana_peel.mdl"
$body banana_peel "banana_peel"
$surfaceprop watermelon
$cdmaterials "entities/vetes/"
$sequence idle "banana_peel" // no animation wanted, so re-using the reference mesh
$collisionmodel "banana_peel_collision" { $concave }