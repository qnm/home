# Adds the settings that name the work org to the declared settings.
if $org == "" then
  .
else
  .sandbox.filesystem.allowWrite += ["~/Developer/\($org)"]
  | .extraKnownMarketplaces."growth-skills" = {
      source: { source: "github", repo: "\($org)/growth-skills" }
    }
end
