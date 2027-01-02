

use "lib/mem.yap"
use "lib/syscall.yap"

// K&R user-heap implementation.
// hopefully more readable than the original. :3

seq Chunk::FB
{
        // number of units, measured by header.
        // this is done to prevent the header
        // from getting sliced.
    UNITS, 
    SIZE, // number of actual qwords stored.
    NEXT, // pointer to next chunk
    PADDING, // everybody needs some extra padding sometimes ;3

    // make sure chunk blocks are 64-byte aligned.
    // just for cache sanity.
    // 8 elems * 8 per => 64 total bytes.
    A1, A2, A3, A4,
}

fn Chunk::GetFreePtr()
{
    static 1 ~ ptr;
    return ptr;
}

fn Chunk::GetPrimalPtr()
{
    // first chunk, ever!
    // globally accessible.
    static Chunk::FB ~ primal;

    return primal;
}


fn Chunk::Local::Init()
{
    jump done ~ Chunk::GetFreePtr().0;

    put primal = Chunk::GetPrimalPtr();

    // initialize free list
    put Chunk::GetFreePtr().0 = primal;

    // initialize primal chunk, making it point to itself.
    //  (the free block for a cyclic linked list)
    put primal.Chunk::FB::NEXT = primal;
    put primal.Chunk::FB::UNITS = 0;

lab done;
}




// --- user heap ---
fn Chunk::New(words)
{
    jump guard_zero_words ~ words == 0;

    put need = ((words + Chunk::FB - 1) / Chunk::FB) + 1;
    Chunk::Local::Init(); // make sure heap is initialized.

    // pointer-write to the end of a chunk
    // can overrun by up to 7 bytes (because of how yascl works).
    // to ensure a margin of safety, each chunk is padded (hehe)
    // with an extra unit of memory.
    put need = need + 1;

    put prev = Chunk::GetFreePtr().0;
    put curr = prev.Chunk::FB::NEXT;


    lab find_loop;
        put units = curr.Chunk::FB::UNITS;
        jump not_big_enough ~ units <  need;
        jump exact_match    ~ units == need;
        jump cut_block;

    lab not_big_enough;
        jump still_in_free_list ~ curr != Chunk::GetFreePtr().0;

        // free list has wrapped around.
        // the heap needs to be expanded.
        put curr = Chunk::MoreCore(need);

    lab still_in_free_list;
        // move to next block.
        put prev = curr;
        put curr = curr.Chunk::FB::NEXT;
    jump find_loop;


lab exact_match;
    put prev.Chunk::FB::NEXT = curr.Chunk::FB::NEXT;
    jump done;

lab cut_block;
    // shrink old.
    put curr.Chunk::FB::UNITS = (curr.Chunk::FB::UNITS) - need;
    // make new.
    put curr = curr : ((curr.Chunk::FB::UNITS) * Chunk::FB);
    put curr.Chunk::FB::UNITS = need;

lab done;
    put Chunk::GetFreePtr().0 = prev;
    put curr.Chunk::FB::SIZE = words; // update metadata
    put base = curr : Chunk::FB;

    return base;

lab guard_zero_words;
    return Mem::NULL;

}


fn Chunk::MoreCore(units)
{
    put MIN_CORE_NUMB = 1024;
    jump units_good ~ units > MIN_CORE_NUMB;
        put units = MIN_CORE_NUMB;
    lab units_good;

    put head = Mem::SmartBreak(units * Chunk::FB);
    put head.Chunk::FB::UNITS = units;

    put base = head : Chunk::FB;
    Chunk::Void(base); //merge into free list

    return Chunk::GetFreePtr().0;
}


fn Chunk::Local::After(chunk)
    // compute head pointer of
    // chunk immediately after chunk.
{
    return chunk : ((chunk.Chunk::FB::UNITS) * Chunk::FB);
}

fn Chunk::Void(ptr)
{
    put head = ptr : (0 - Chunk::FB);
    put head.Chunk::FB::SIZE = 0;
    put neigh = Chunk::GetFreePtr().0;

    lab find_neighbor_loop;
        put next = neigh.Chunk::FB::NEXT;

        put neigh_before_head = neigh < head;
        put  head_before_next = head  < next;

        // block has been found on bounds enter.
        jump found ~ neigh_before_head & head_before_next;

        // special check for physical free list memory wrap around.
        put last = Bool::Not(neigh < next);
        put semibound = neigh_before_head | head_before_next;
        jump found ~ last & semibound;

        put neigh = next;
        jump find_neighbor_loop;
    lab found;



    put next_units  = next .Chunk::FB::UNITS;
    put head_units  = head .Chunk::FB::UNITS;

    jump no_forward_coalesce ~ Chunk::Local::After(head) != next;
        put head.Chunk::FB::UNITS = head_units + next_units;
        put next = next.Chunk::FB::NEXT;
    lab no_forward_coalesce;
    put head.Chunk::FB::NEXT = next;



    put head_units  = head .Chunk::FB::UNITS;
    put neigh_units = neigh.Chunk::FB::UNITS;

    jump no_backward_coalesce ~ Chunk::Local::After(neigh) != head;
        put neigh.Chunk::FB::UNITS = neigh_units + head_units;
        put head = head.Chunk::FB::NEXT;
    lab no_backward_coalesce;
    put neigh.Chunk::FB::NEXT = head;

    put Chunk::GetFreePtr().0 = neigh;
}

fn Chunk::Size(ptr)
{
    put head = ptr : (0 - Chunk::FB);
    return head.Chunk::FB::SIZE;
}

fn Chunk::Copy(ptr)
{
    put size = Chunk::Size(ptr);

    put new = Chunk::New(size);
    Mem::Cpy(new, ptr, size);

    return new;
}
