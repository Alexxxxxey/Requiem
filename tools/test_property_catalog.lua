local catalog=require('scripts.Requiem.property_catalog')
assert(catalog.lookup('ALD-RUHN, VENIM MANOR PRIVATE QUARTERS').access=='PRIVATE')
assert(catalog.lookup('ald-ruhn, sarethi manor').access=='MIXED')
assert(catalog.lookup('new mod interior').reviewStatus=='UNLISTED')
assert(catalog.lookup('new mod interior').access=='UNKNOWN')
assert(catalog.lookup('new mod interior').restPolicy=='UNKNOWN')
assert(catalog.lookup("seyda neen, fargoth's house").restPolicy=='RESTRICTED')
assert(catalog.lookup('balmora, eight plates').restPolicy=='NATIVE')
local data=require('scripts.Requiem.property_catalog_data')
local n=0
for id,row in pairs(data.cells) do
    n=n+1
    if row.reviewStatus~='REVIEWED' then assert(catalog.lookup(id).access=='UNKNOWN') end
end
assert(n>0)
local shop=catalog.lookup('pelagiad, mebestien ence: trader')
assert(shop.reviewStatus=='REVIEWED' and shop.kind=='SHOP' and shop.access=='MIXED')
assert(#shop.ownerNpcIds==1 and shop.ownerNpcIds[1]=='mebestian ence')
-- No references or world mutation APIs are available to this module.
print('property catalog: lookup, reviewed/proposed distinction and unknown-cell behavior pass')
