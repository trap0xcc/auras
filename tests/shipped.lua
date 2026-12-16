-- The shipped auras, scanned once for every test file that reads them (a scan reads and checks every
-- definition, 0.35 s); require caches it. Tests only read it: tests/stock.lua checks nobody changed it.
return require('tools.repo').scan('auras')
