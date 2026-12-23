// Compiled alongside the checkout's Store module in an isolated host crate.
#![allow(dead_code)]
mod github;
fn main() -> Result<(), String> {
    let args: Vec<_> = std::env::args().collect();
    let (repo, id) = (&args[1], &args[2]);
    let name = repo.split_once('/').ok_or("Expected owner/repo")?.1;
    if github::normalize_repo(repo).as_ref() != Some(repo)
        || github::derive_pkg_id(repo, name).as_ref() != Some(id) {
        return Err("Store derived a different ID".into());
    }
    let search = std::fs::read("search.json").map_err(|e| e.to_string())?;
    let found = github::parse_search_json(&search)?;
    if found.len() != 1 || found[0].pkg_id != *id {
        return Err("Listing ID mismatch".into());
    }
    println!("Store listing: {} ({})", found[0].title, found[0].pkg_id);
    let json = std::fs::read(&args[3]).map_err(|e| e.to_string())?;
    let asset = github::pick_release_asset(&json, id, github::TargetArch::Aarch64)?
        .ok_or("No selectable ARM64 release")?;
    if asset.name != format!("{id}-aarch64.vbdl") {
        return Err(format!("Unexpected asset {}", asset.name));
    }
    let mut file = std::fs::File::open(&args[4]).map_err(|e| e.to_string())?;
    let mut last = String::new();
    let mut bytes = 0u64;
    github::stream_vbdl_with_ops(&mut file, Some(asset.size), id,
        &github::derive_title(name, id),
        &mut |chunk| { bytes += chunk.len() as u64; Ok(()) },
        &mut |cmd| { last = cmd.to_owned(); "ok".into() }, &|_| {})?;
    if bytes != asset.size || last != format!("install-app .bundle-end {id} {bytes} {}", args[5]) {
        return Err("Store finalization mismatch".into());
    }
    println!("Store selected {} and streamed {bytes} bytes to a simulated installer", asset.name);
    Ok(())
}
