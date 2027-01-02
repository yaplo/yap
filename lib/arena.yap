
use "lib/mem.yap"
use "lib/chunk.yap"

// based on tsoding's design (uwu merry me sexy russian programmer)
// https://github.com/tsoding/arena.git

seq Arena::Region
    // region header
{
    BUMP, // bump allocation pointer
    NEXT, // next region (set once region is full)
}

seq Arena
{
    CAP,  // capacity per region
    ROOT, // Arena::Region
    ITER, // Arena::Region
}


fn Arena::RegionMake(cap)
{
    put region = Chunk::New(cap : Arena::Region);
    put region.Arena::Region::BUMP = region : Arena::Region;
    put region.Arena::Region::NEXT = Mem::NULL;
    return region;
}
fn Arena::RegionUsed(region)
    // how many words are used up
    // already in region?
{
    put base = region : Arena::Region;
    put bump = region.Arena::Region::BUMP;
    return (bump - base) >> 3;
}

fn Arena::Create(cap)
{
    put root = Arena::RegionMake(cap);

    put arena = Chunk::New(Arena);
    put arena.Arena::CAP  = cap;
    put arena.Arena::ROOT = root;
    put arena.Arena::ITER = root;

    return arena;
}


fn Arena::Ensure(ar, need)
    // ensure needed space is present
    // in region, otherwise allocation new
{
    put iter = ar.Arena::ITER;
    put cap  = ar.Arena::CAP ;

    put used  = Arena::RegionUsed(iter);
    put space = cap - used;
    jump good ~ space > need;

    // freeze region and make new one
    put new = Arena::RegionMake(cap);
    put iter.Arena::Region::NEXT = new;
    put ar.Arena::ITER = new;

lab good;
}


fn Arena::New(ar, word)
{
    Arena::Ensure(ar, word);
    put iter = ar.Arena::ITER;

    put out = iter.Arena::Region::BUMP;
    put       iter.Arena::Region::BUMP = out : word;
    return out;
}

fn Arena::Void(ar)
{
    put iter = ar.Arena::ROOT;
    Chunk::Void(ar);

    lab loop;
        put next = iter.Arena::Region::NEXT;
        Chunk::Void(iter);
        put iter = next;
    jump loop ~ iter;
}
