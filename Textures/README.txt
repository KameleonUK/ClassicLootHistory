Textures required by LootHistory that do not exist in the 1.12.1 client
and must be extracted from a later client (Cataclysm+, where this frame
originates) and placed in this folder:

  LootToast.blp
    - Retail path: Interface\LootFrame\LootToast
    - Used for the small item-name border art (divider strip, left/mid/right
      name-border pieces, icon border). Referenced via TexCoords in
      LootHistoryItemTemplate, so the whole sheet must be extracted, not a
      cropped piece.

  LootHistory-NewItemGlow.blp
    - Retail path: Interface\LootFrame\LootHistory-NewItemGlow
    - The "new/updated roll" highlight glow behind an item row
      (itemFrame.ActiveHighlight). This is LootHistory-specific art with no
      vanilla equivalent.

Also verify/extract if your specific 1.12.1 build is missing them
(present in most builds, but only spot-checked against a partial MPQ
extraction while porting):

  Interface\Buttons\UI-GroupLoot-Coin-Up.blp / -Down.blp / -Highlight.blp
    - Greed roll icon. Vanilla ships Dice (Need) and Pass icons, but no
      Coin (Greed) icon was found in the checked extraction.

Confirmed already present in 1.12.1 and used as-is (no extraction needed):
  Interface\Buttons\UI-MinusButton-*, UI-PlusButton-*
  Interface\Buttons\UI-CheckBox-Check
  Interface\Buttons\UI-Panel-MinimizeButton-*
  Interface\Buttons\UI-GroupLoot-Dice-*, UI-GroupLoot-Pass-*
  Interface\Icons\INV_Misc_QuestionMark
  Interface\Tooltips\UI-Tooltip-Background / UI-Tooltip-Border

No sound files are used by this addon.
