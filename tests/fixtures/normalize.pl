# Store-path normalizer (02-RESEARCH Pitfall 4). Usage: perl -p tests/fixtures/normalize.pl
s{/nix/store/[0-9a-z]{32}-([A-Za-z_][\w+.]*(?:-[A-Za-z_][\w+.]*)*?)(?:-(?:[0-9a-f]{40}|\d[\w.+-]*?))?(?=/|"|\s|'|$)}{\@STORE\@/$1}g;
